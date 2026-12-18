#if DEBUG
import Foundation
import MCP
import NIOCore
import NIOHTTP1
import NIOPosix
import SwiftData
import SwiftUI

struct IncomesLocalMCPProbe: View {
    static let launchArgument = "--incomes-local-mcp-probe"
    static let port = 18_765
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

    private static func makeStatefulTransport() -> StatefulHTTPServerTransport {
        .init(
            validators: [
                OriginValidator.localhost(port: port),
                AcceptHeaderValidator(mode: .requiresEventStream),
                ContentTypeValidator(),
                ProtocolVersionValidator(),
                SessionValidator()
            ]
        )
    }

    private static func makeStatelessTransport() -> StatelessHTTPServerTransport {
        .init(
            validators: [
                OriginValidator.localhost(port: port),
                AcceptHeaderValidator(mode: .requiresJSON),
                ContentTypeValidator(),
                ProtocolVersionValidator()
            ]
        )
    }

    private static func bind(
        token: String,
        respond: @escaping @Sendable (HTTPRequest) async -> HTTPResponse
    ) async throws -> any Channel {
        try await ServerBootstrap(group: MultiThreadedEventLoopGroup.singleton)
            .childChannelInitializer { channel in
                channel.pipeline.configureHTTPServerPipeline().flatMap {
                    channel.pipeline.addHandler(IncomesLocalMCPHTTPHandler(token: token, respond: respond))
                }
            }
            .bind(host: "127.0.0.1", port: port)
            .get()
    }

    private func serveSampleLedger() async throws {
        guard let token = ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"],
              token.utf8.count >= Self.minimumTokenLength else {
            status = "Set INCOMES_MCP_TOKEN before launching the sample."
            return
        }

        let container = try Self.makeSampleContainer()
        let stateful = Self.makeStatefulTransport()
        let stateless = Self.makeStatelessTransport()
        let handshakeServer = await Self.makeServer(container: container)
        let statelessServer = await Self.makeServer(container: container)

        do {
            try await handshakeServer.start(transport: stateful)
            try await statelessServer.start(transport: stateless)
            let channel = try await Self.bind(token: token) { request in
                if request.statelessProtocolVersion != nil {
                    return await stateless.handleRequest(request)
                }
                return await stateful.handleRequest(request)
            }
            status = "Incomes sample MCP: http://127.0.0.1:\(Self.port)/mcp"
            try await withTaskCancellationHandler {
                try await channel.closeFuture.get()
            } onCancel: {
                channel.close(promise: nil)
            }
        } catch {
            await handshakeServer.stop()
            await statelessServer.stop()
            throw error
        }
        await handshakeServer.stop()
        await statelessServer.stop()
    }
}
#endif
