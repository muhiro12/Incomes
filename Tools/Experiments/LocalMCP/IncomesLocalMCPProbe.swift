#if DEBUG
import Foundation
import MCP
import SwiftData
import SwiftUI

struct IncomesLocalMCPProbe: View {
    static let launchArgument = "--incomes-local-mcp-probe"
    private static let minimumTokenLength = 32
    private static let sampleTimestamp: TimeInterval = 1_800_000_000

    static var shouldLaunch: Bool {
        ProcessInfo.processInfo.isiOSAppOnMac
            && ProcessInfo.processInfo.arguments.contains(launchArgument)
    }

    @State private var status = "Starting the local MCP sample ledger…"

    var body: some View {
        Text(verbatim: status)
            .padding()
            .task {
                do {
                    try await serveSampleLedger()
                } catch is CancellationError {
                    return
                } catch {
                    status = "Local MCP sample could not start: \(error.localizedDescription)"
                }
            }
    }

    private static func makeSampleContainer() throws -> ModelContainer {
        let container = try ModelContainerFactory.inMemory()
        try SampleDataOperations.seedAndSave(
            context: container.mainContext,
            profile: .minimal,
            baseDate: .init(timeIntervalSince1970: Self.sampleTimestamp),
            locale: .init(identifier: "ja_JP")
        )

        return container
    }

    private static func makeServer(container: ModelContainer) async -> Server {
        let tool = Tool(
            name: "get_sample_ledger_balance",
            description: "Returns the saved balance of the isolated Incomes sample ledger.",
            inputSchema: [
                "type": "object",
                "properties": ["ledger": ["type": "string", "enum": ["sample"]]],
                "required": ["ledger"],
                "additionalProperties": false
            ],
            annotations: [.readOnly]
        )

        let server = Server(name: "incomes-sample", version: "0.1.0")
        await server.addTool(tool) { arguments, _ in
            guard arguments.count == 1, arguments["ledger"]?.stringValue == "sample" else {
                throw MCPError.invalidParams("Specify the sample ledger explicitly.")
            }
            return try await MainActor.run {
                let balance = try LedgerBalanceOperations.snapshot(
                    context: container.mainContext,
                    ledgerIdentifier: .default
                ).latestBalance
                let encoded = try JSONEncoder().encode(balance)
                guard let value = String(bytes: encoded, encoding: .utf8) else {
                    throw MCPError.internalError("Cannot encode the sample balance.")
                }
                return .text(value)
            }
        }
        return server
    }

    private func serveSampleLedger() async throws {
        guard let token = ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"],
              token.utf8.count >= Self.minimumTokenLength else {
            status = "Set INCOMES_MCP_TOKEN before launching the sample."
            return
        }

        let container = try Self.makeSampleContainer()
        let server = IncomesLocalMCPServer {
            await Self.makeServer(container: container)
        }
        try await server.run(token: token) {
            status = "Incomes sample MCP: \(IncomesLocalMCPServer.endpoint)"
        }
    }
}
#endif
