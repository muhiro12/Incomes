import Foundation
import MCP
import NIOCore
import NIOHTTP1
import NIOPosix

@MainActor
final class IncomesLocalMCPServer {
    static let port = 18_765
    static let endpoint = "http://127.0.0.1:\(port)/mcp"

    private let makeServer: @MainActor () async -> Server

    init(makeServer: @escaping @MainActor () async -> Server) {
        self.makeServer = makeServer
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
            .serverChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .childChannelInitializer { channel in
                channel.pipeline.configureHTTPServerPipeline().flatMap {
                    channel.pipeline.addHandler(IncomesLocalMCPHTTPHandler(token: token, respond: respond))
                }
            }
            .bind(host: "127.0.0.1", port: port)
            .get()
    }

    func run(token: String, onReady: @MainActor () -> Void) async throws {
        let sessions = IncomesLocalMCPSessions(makeServer: makeServer)
        let stateless = Self.makeStatelessTransport()
        let statelessServer = await makeServer()
        do {
            try Task.checkCancellation()
            try await statelessServer.start(transport: stateless)
            let channel = try await Self.bind(token: token) { request in
                if request.statelessProtocolVersion != nil {
                    return await stateless.handleRequest(request)
                }
                return await sessions.handle(request)
            }
            if !Task.isCancelled {
                onReady()
            }
            try await withTaskCancellationHandler {
                try await channel.closeFuture.get()
            } onCancel: {
                channel.close(promise: nil)
            }
        } catch {
            await sessions.stop()
            await statelessServer.stop()
            throw error
        }
        await sessions.stop()
        await statelessServer.stop()
    }
}
