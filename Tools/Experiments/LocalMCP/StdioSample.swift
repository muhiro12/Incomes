import Foundation
import MCP
import SwiftData

/// Entry point of the disposable Mac target. Never start the regular app or its HTTP listener.
@main
@MainActor
final class StdioSample {
    private var environment: IncomesPlatformEnvironment?

    static func main() async throws {
        guard Bundle.main.bundleIdentifier == "com.example.IncomesStdioSample",
              CommandLine.arguments.dropFirst() == ["--stdio"],
              ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] == nil else {
            return
        }

        let sample = StdioSample()
        let server = Server(name: "incomes-stdio-sample", version: "0.1.0")
        for action in IncomesMCPAction.catalog {
            await server.addTool(action.tool) { arguments, _ in
                try await .text(sample.call(action, arguments: arguments))
            }
        }
        try await server.start(transport: StdioTransport())
        try await server.waitUntilFinished()
    }

    private func call(_ action: IncomesMCPAction, arguments: [String: MCP.Value]) async throws -> String {
        guard action.access == .read,
              action.name == "get_ledger_balance" || action.name == "get_all_items_count" else {
            throw MCPError.invalidRequest("This sample permits balance and count reads only.")
        }
        let platform = try sampleEnvironment()
        let input = try IncomesMCPInput(
            services: .init(
                context: platform.modelContainer.mainContext,
                notificationService: platform.notificationService,
                logging: platform.logging,
                inbox: platform.routeInbox
            ),
            access: IncomesLocalMCPAccess(),
            fields: action.fields,
            arguments: arguments
        )
        return try await IncomesMCPOutput.encode(action.execute(input))
    }

    private func sampleEnvironment() throws -> IncomesPlatformEnvironment {
        if let environment {
            return environment
        }
        let container = try ModelContainerFactory.inMemory()
        guard container.configurations.allSatisfy({ configuration in
            configuration.isStoredInMemoryOnly && configuration.cloudKitContainerIdentifier == nil
        }) else {
            throw MCPError.internalError("Expected an isolated in-memory store.")
        }
        try SampleDataOperations.seedAndSave(context: container.mainContext, profile: .minimal)
        let platform = IncomesPlatformEnvironmentFactory.make(
            modelContainer: container,
            platformMode: .preview,
            logging: IncomesLogging.makePreviewBootstrap()
        )
        environment = platform
        FileHandle.standardError.write(Data("Incomes sample opened\n".utf8))
        return platform
    }
}
