#if os(macOS)
import AppKit
import MCP
import MHPlatform
import Observation
import SwiftData
import SwiftUI

/// Every connection uses the open app's services. Only one tool may run at a time.
@MainActor
@Observable
final class IncomesLocalMCPAccess {
    enum Display {
        case item
        case list
        case charts
    }

    enum Prompt {
        case client(IncomesMCPClient)
        case ledger(String)
    }

    enum Decision {
        case deny
        case allow
        case allowFor24Hours
    }

    #if DEBUG
    static let serverName = "incomes-debug"
    #else
    static let serverName = "incomes"
    #endif

    static let clientWarning = LocalizedStringResource(
        """
        MCP clients can read all ledgers, add, edit and delete items, and rename ledgers without asking again. \
        Depending on its settings, the client may send your financial data to external services, including AI providers.
        """
    )
    private static let planRequired = LocalizedStringResource(
        """
        Creating or editing additional ledgers and their items requires the Monthly Plan. \
        Check your subscription in Incomes settings.
        """
    )
    static let shared = IncomesLocalMCPAccess()
    private(set) var failed = false
    private(set) var permissions: IncomesMCPPermissions

    private let file: URL
    private let now: () -> Date
    private let ask: @MainActor (Prompt) async -> Decision
    private var platform: IncomesPlatformEnvironment?
    private var listener: DispatchSourceRead?
    private var sessions = [Int32: IncomesMCPClient]()
    private var declined = Set<Int32>()
    private var operation: Task<String, Error>?
    private var activeSocket: Int32?
    private var resultWindow: NSWindow?

    var enabled: Bool {
        listener != nil
    }

    init(
        file: URL = IncomesMCPPermissions.file,
        now: @escaping () -> Date = { .now },
        ask: @escaping @MainActor (Prompt) async -> Decision = requestApproval
    ) {
        self.file = file
        self.now = now
        self.ask = ask
        permissions = .load(from: file)
    }

    func configure(_ platform: IncomesPlatformEnvironment) {
        self.platform = platform
        if permissions.enabled {
            enable()
        }
    }

    func enable() {
        guard !enabled, platform != nil else {
            return
        }
        do {
            let socket = try IncomesMCPSocket.listenForClients()
            let source = DispatchSource.makeReadSource(fileDescriptor: socket, queue: .main)
            source.setEventHandler { [weak self] in
                self?.acceptClient(socket)
            }
            source.setCancelHandler {
                close(socket)
            }
            listener = source
            source.activate()
            var updated = permissions
            updated.enabled = true
            try update(updated)
        } catch {
            listener?.cancel()
            listener = nil
            failed = true
        }
    }

    func disable() {
        listener?.cancel()
        listener = nil
        for socket in Array(sessions.keys) {
            disconnect(socket)
        }
        reducePermissions(to: .init())
    }

    func revoke(_ client: IncomesMCPClient) {
        for (socket, connected) in sessions where connected == client {
            disconnect(socket)
        }
        var updated = permissions
        updated.grants.removeAll { $0.client == client }
        reducePermissions(to: updated)
    }

    private func reducePermissions(to updated: IncomesMCPPermissions) {
        permissions = updated
        do {
            try updated.save(to: file)
            failed = false
        } catch {
            // If an atomic replacement failed, discard the stale grants when possible.
            unlink(file.path)
            failed = true
        }
    }

    private func update(_ updated: IncomesMCPPermissions) throws {
        try updated.save(to: file)
        permissions = updated
        failed = false
    }

    private func disconnect(_ socket: Int32) {
        sessions[socket] = nil
        if activeSocket == socket {
            operation?.cancel()
        }
        shutdown(socket, SHUT_RDWR)
    }

    private func acceptClient(_ listenerSocket: Int32) {
        let socket = accept(listenerSocket, nil, nil)
        guard socket >= 0 else {
            return
        }
        guard enabled, let client = IncomesMCPClient.identify(socket) else {
            close(socket)
            return
        }
        sessions[socket] = client
        Task {
            await serve(socket)
        }
    }

    private func serve(_ socket: Int32) async {
        defer {
            declined.remove(socket)
            sessions[socket] = nil
            close(socket)
        }
        let server = Server(name: Self.serverName, version: "0.3.0")
        for action in IncomesMCPAction.catalog {
            await server.addTool(action.tool) { [weak self] arguments, _ in
                guard let self else {
                    throw CancellationError()
                }
                return try await call(action, arguments: arguments, socket: socket)
            }
        }
        do {
            let transport = StdioTransport(input: .init(rawValue: socket), output: .init(rawValue: socket))
            try await server.start(transport: transport)
            try await server.waitUntilFinished()
            await server.stop()
        } catch {
            await server.stop()
        }
    }

    private func authorize(_ socket: Int32) async throws {
        guard !declined.contains(socket), let client = sessions[socket],
              client == IncomesMCPClient.identify(socket) else {
            throw CancellationError()
        }
        let requestDate = now()
        guard !permissions.grants.contains(where: { $0.client == client && $0.isActive(at: requestDate) }) else {
            return
        }
        let decision = await ask(.client(client))
        guard decision != .deny else {
            declined.insert(socket)
            throw CancellationError()
        }
        guard sessions[socket] == client, IncomesMCPClient.identify(socket) == client else {
            throw CancellationError()
        }
        try Task.checkCancellation()
        var updated = permissions
        let day: TimeInterval = 86_400
        let expiresAt = decision == .allowFor24Hours ? now().addingTimeInterval(day) : nil
        updated.grants.removeAll { $0.client == client }
        updated.grants.append(.init(client: client, expiresAt: expiresAt))
        do {
            try update(updated)
        } catch {
            failed = true
            throw error
        }
    }

    private func call(
        _ action: IncomesMCPAction,
        arguments: [String: MCP.Value],
        socket: Int32
    ) async throws -> CallTool.Result {
        try Task.checkCancellation()
        guard let platform, sessions[socket] != nil else {
            throw MCPError.invalidRequest("Connection closed.")
        }
        guard operation == nil else {
            throw MCPError.invalidRequest("Wait for the current request to finish.")
        }
        let task = Task {
            try Task.checkCancellation()
            try await authorize(socket)
            let input = try IncomesMCPInput(
                services: .init(
                    context: platform.modelContainer.mainContext,
                    notificationService: platform.notificationService,
                    logging: platform.logging,
                    inbox: platform.routeInbox
                ),
                access: self,
                fields: action.fields,
                arguments: arguments
            )
            let result = try await action.execute(input)
            try Task.checkCancellation()
            return try IncomesMCPOutput.encode(result)
        }
        activeSocket = socket
        operation = task
        defer {
            operation = nil
            activeSocket = nil
        }
        do {
            return try await withTaskCancellationHandler {
                try await .text(task.value)
            } onCancel: {
                task.cancel()
            }
        } catch let error as MCPError {
            throw error
        } catch is CancellationError {
            throw MCPError.invalidRequest("Access expired or the request was declined.")
        } catch {
            if Self.requiresPlan(error) {
                return .error(String(localized: Self.planRequired))
            }
            throw MCPError.internalError("Incomes could not complete the operation. Check before retrying.")
        }
    }
}

private extension IncomesLocalMCPAccess {
    static func requiresPlan(_ error: any Error) -> Bool {
        // The item workflow keeps only the localized description. Match the exact
        // operation failure, never a post-save step or an arbitrary error's text.
        if let failure = error as? MHMutationWorkflowError {
            return failure == .operation(LedgerError.premiumRequired.localizedDescription)
        }
        let ledgerError = (error as? IncomesIntentError)?.ledgerError ?? (error as? LedgerError)
        return ledgerError == .premiumRequired
    }

    static func requestApproval(_ prompt: Prompt) -> Decision {
        NSApp.activate()
        let alert = NSAlert()
        switch prompt {
        case .client(let client):
            let warning = String(localized: clientWarning)
            let team = String(localized: "Team ID")
            alert.messageText = String(localized: "Allow this MCP client?")
            alert.informativeText = "\(client.identifier)\n\(team)  \(client.team)\n\n\(warning)"
            alert.addButton(withTitle: String(localized: "Don’t Allow"))
            alert.addButton(withTitle: String(localized: "Allow for 24 Hours"))
            alert.addButton(withTitle: String(localized: "Always Allow"))
            switch alert.runModal() {
            case .alertSecondButtonReturn:
                return .allowFor24Hours
            case .alertThirdButtonReturn:
                return .allow
            default:
                return .deny
            }
        case .ledger(let details):
            alert.messageText = String(localized: CreateLedgerIntent.title)
            alert.informativeText = details
            alert.addButton(withTitle: String(localized: "Cancel"))
            alert.addButton(withTitle: String(localized: "Allow"))
            return alert.runModal() == .alertSecondButtonReturn ? .allow : .deny
        }
    }
}

extension IncomesLocalMCPAccess {
    func confirm(_ details: String) async throws {
        try Task.checkCancellation()
        guard await ask(.ledger(details)) == .allow else {
            throw CancellationError()
        }
        try Task.checkCancellation()
    }

    func open(_ route: IncomesRoute) async throws {
        try Task.checkCancellation()
        guard let platform else {
            throw CancellationError()
        }
        NSApp.activate()
        await platform.routeInbox.deliver(route)
    }

    func show(_ entities: [ItemEntity], as display: Display, context: ModelContext) throws {
        try Task.checkCancellation()
        guard let platform else {
            throw CancellationError()
        }
        let result = try IncomesMCPResultView(display: display, models: entities.map { try $0.model(in: context) })
            .incomesBasePlatformEnvironment(platform)
        let controller = NSHostingController(rootView: result)
        let window: NSWindow
        if let resultWindow {
            window = resultWindow
            window.contentViewController = controller
        } else {
            window = NSWindow(contentViewController: controller)
            window.isReleasedWhenClosed = false
            window.title = "MCP"
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        resultWindow = window
    }
}
#endif
