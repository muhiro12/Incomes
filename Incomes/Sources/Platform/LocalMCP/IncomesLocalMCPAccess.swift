#if os(macOS)
import AppKit
import MCP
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

    static let shared = IncomesLocalMCPAccess()
    private(set) var failed = false
    private(set) var permissions: IncomesMCPPermissions

    private let file: URL
    private let ask: @MainActor (String, String) async -> Bool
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
        ask: @escaping @MainActor (String, String) async -> Bool = requestApproval
    ) {
        self.file = file
        self.ask = ask
        permissions = .load(from: file)
    }

    private static func requestApproval(_ title: String, details: String) -> Bool {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = details
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.addButton(withTitle: String(localized: "Allow"))
        return alert.runModal() == .alertSecondButtonReturn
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
        updated.clients.removeAll { $0 == client }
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
        let server = Server(name: "incomes", version: "0.3.0")
        for action in IncomesMCPAction.catalog {
            await server.addTool(action.tool) { [weak self] arguments, _ in
                guard let self else {
                    throw CancellationError()
                }
                return try await .text(call(action, arguments: arguments, socket: socket))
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
        guard !permissions.clients.contains(client) else {
            return
        }
        let warning = String(
            localized: "MCP clients can read all ledgers, add items and rename ledgers without asking again."
        )
        let team = String(localized: "Team ID")
        let details = "\(client.identifier)\n\(team)  \(client.team)\n\n\(warning)"
        guard await ask(String(localized: "Allow this MCP client?"), details) else {
            declined.insert(socket)
            throw CancellationError()
        }
        guard sessions[socket] == client, IncomesMCPClient.identify(socket) == client else {
            throw CancellationError()
        }
        try Task.checkCancellation()
        var updated = permissions
        updated.clients.append(client)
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
    ) async throws -> String {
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
                try await task.value
            } onCancel: {
                task.cancel()
            }
        } catch let error as MCPError {
            throw error
        } catch is CancellationError {
            throw MCPError.invalidRequest("Access expired or the request was declined.")
        } catch {
            throw MCPError.internalError("Incomes could not complete the operation. Check before retrying.")
        }
    }
}

extension IncomesLocalMCPAccess {
    func confirm(_ details: String) async throws {
        try Task.checkCancellation()
        guard await ask(String(localized: CreateLedgerIntent.title), details) else {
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
