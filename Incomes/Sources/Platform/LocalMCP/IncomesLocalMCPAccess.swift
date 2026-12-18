import Foundation
import MCP
import Observation
import SwiftData

/// One grant per visit. Authenticate again after every stop, even on an existing connection.
@MainActor
@Observable
final class IncomesLocalMCPAccess {
    struct Approval: Identifiable {
        let id: UUID
        let title: LocalizedStringResource
        let details: String
        let decision: CheckedContinuation<Bool, Never>
    }

    enum Display {
        case item
        case list
        case charts
    }

    private static let lifetimeSeconds = 600
    private static let tokenBytes = 32

    private let makeToken: () -> String
    private(set) var token: String?
    private(set) var failed = false
    private(set) var approval: Approval?
    private(set) var display: Display?
    private(set) var models = [Item]()
    private var services: IncomesMCPInput.Services?
    private var listener: Task<Void, Never>?
    private var expiry: Task<Void, Never>?
    private var operation: Task<String, Error>?
    private var activeTitle: LocalizedStringResource?

    var isRunning: Bool {
        listener != nil
    }

    init(makeToken: @escaping () -> String = {
        "incomes_" + Data((0..<IncomesLocalMCPAccess.tokenBytes).map { _ in
            UInt8.random(in: .min ... .max)
        }).base64EncodedString()
    }) {
        self.makeToken = makeToken
    }

    func start(_ services: IncomesMCPInput.Services) {
        guard ProcessInfo.processInfo.isiOSAppOnMac, listener == nil else {
            return
        }
        failed = false
        self.services = services
        let token = makeToken()
        let server = IncomesLocalMCPServer { [weak self] in
            let server = Server(name: "incomes", version: "0.2.0")
            await self?.register(on: server, token: token)
            return server
        }
        listener = Task { [weak self] in
            defer {
                self?.stop()
                self?.listener = nil
            }
            do {
                try await server.run(token: token) {
                    self?.activate(token)
                }
            } catch {
                self?.failed = !Task.isCancelled
            }
        }
    }

    func stop() {
        token = nil
        operation?.cancel()
        if let approval {
            decide(false, for: approval.id)
        }
        listener?.cancel()
        expiry?.cancel()
        services = nil
        models = []
        display = nil
    }

    func decide(_ allow: Bool, for identifier: UUID) {
        guard let pending = approval, pending.id == identifier else {
            return
        }
        approval = nil
        pending.decision.resume(returning: allow)
    }

    func confirm(_ details: String) async throws {
        guard let activeTitle, token != nil, approval == nil else {
            throw CancellationError()
        }
        try Task.checkCancellation()
        let identifier = UUID()
        let allowed = await withTaskCancellationHandler {
            await withCheckedContinuation { decision in
                approval = Approval(id: identifier, title: activeTitle, details: details, decision: decision)
            }
        } onCancel: {
            Task { @MainActor in
                self.decide(false, for: identifier)
            }
        }
        try Task.checkCancellation()
        guard allowed, token != nil else {
            throw CancellationError()
        }
    }

    func open(_ route: IncomesRoute) async throws {
        try Task.checkCancellation()
        guard let inbox = services?.inbox else {
            throw CancellationError()
        }
        await inbox.deliver(route)
    }

    func show(_ entities: [ItemEntity], as display: Display, context: ModelContext) throws {
        try Task.checkCancellation()
        models = try entities.map { try $0.model(in: context) }
        self.display = display
    }

    private func activate(_ token: String) {
        self.token = token
        expiry = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(Self.lifetimeSeconds))
                self?.stop()
            } catch {
                return
            }
        }
    }

    private func register(on server: Server, token: String) async {
        for action in IncomesMCPAction.catalog {
            await server.addTool(action.tool) { [weak self] arguments, _ in
                guard let self else {
                    throw CancellationError()
                }
                do {
                    return try await .text(call(action, arguments: arguments, token: token))
                } catch let error as MCPError {
                    throw error
                } catch is CancellationError {
                    throw MCPError.invalidRequest("Access expired or the request was declined.")
                } catch {
                    throw MCPError.internalError("Incomes could not complete the operation. Check before retrying.")
                }
            }
        }
    }

    private func call(
        _ action: IncomesMCPAction,
        arguments: [String: MCP.Value],
        token: String
    ) async throws -> String {
        try Task.checkCancellation()
        guard token == self.token, let services else {
            throw CancellationError()
        }
        guard operation == nil else {
            throw MCPError.invalidRequest("Wait for the current request to finish.")
        }
        let input = try IncomesMCPInput(
            services: services,
            access: self,
            fields: action.fields,
            arguments: arguments
        )
        activeTitle = action.title
        let task = Task {
            try Task.checkCancellation()
            if action.access == .confirm {
                let details = try input.review()
                try await confirm(details)
                guard try details == input.review() else {
                    throw MCPError.invalidRequest("The selection changed. Review it again.")
                }
            }
            let result = try await action.execute(input)
            try Task.checkCancellation()
            return try IncomesMCPOutput.encode(result)
        }
        operation = task
        defer {
            operation = nil
            activeTitle = nil
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }
}
