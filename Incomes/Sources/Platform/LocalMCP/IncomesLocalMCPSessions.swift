#if DEBUG
import Foundation
import MCP
import NIOHTTP1

/// A client can exit without sending DELETE. Keep only the most recent sample sessions.
@MainActor
final class IncomesLocalMCPSessions {
    private struct Session {
        let identifier: String
        let server: Server
        let transport: StatefulHTTPServerTransport
    }

    private static let limit = 4
    private let makeServer: @MainActor () async -> Server
    private var sessions = [Session]()
    private var pending = 0
    private var stopped = false

    init(makeServer: @escaping @MainActor () async -> Server) {
        self.makeServer = makeServer
    }

    func handle(_ request: HTTPRequest) async -> HTTPResponse {
        guard !stopped else {
            return .error(statusCode: Int(HTTPResponseStatus.serviceUnavailable.code), .internalError("Probe stopped"))
        }
        guard let identifier = request.value(forHeader: HTTPHeaderName.sessionID) else {
            return await initialize(request)
        }
        guard let session = sessions.first(where: { $0.identifier == identifier }) else {
            return .error(statusCode: Int(HTTPResponseStatus.notFound.code), .invalidRequest("Unknown session"))
        }

        let response = await session.transport.handleRequest(request)
        if request.method == "DELETE", response.statusCode == Int(HTTPResponseStatus.ok.code) {
            sessions.removeAll { $0.identifier == identifier }
            await session.server.stop()
        }
        return response
    }

    func stop() async {
        stopped = true
        let remaining = sessions
        sessions.removeAll()
        for session in remaining {
            await session.server.stop()
        }
    }

    private func initialize(_ request: HTTPRequest) async -> HTTPResponse {
        // The transport assigns an ID before the server decodes the initialization parameters.
        guard request.method == "POST",
              let body = request.body,
              let message = try? JSONDecoder().decode(Request<Initialize>.self, from: body),
              message.method == Initialize.name else {
            return .error(statusCode: Int(HTTPResponseStatus.badRequest.code), .invalidRequest("Initialize first"))
        }
        guard pending < Self.limit else {
            return .error(statusCode: Int(HTTPResponseStatus.serviceUnavailable.code), .internalError("Probe busy"))
        }
        pending += 1
        defer {
            pending -= 1
        }
        let transport = StatefulHTTPServerTransport(
            validators: [
                OriginValidator.localhost(port: IncomesLocalMCPProbe.port),
                AcceptHeaderValidator(mode: .requiresEventStream),
                ContentTypeValidator(),
                ProtocolVersionValidator(),
                SessionValidator()
            ]
        )
        let server = await makeServer()
        do {
            try await server.start(transport: transport)
        } catch {
            await server.stop()
            return .error(
                statusCode: Int(HTTPResponseStatus.internalServerError.code),
                .internalError("Cannot start session")
            )
        }
        let response = await transport.handleRequest(request)
        guard !stopped, let identifier = response.headers[HTTPHeaderName.sessionID], case .stream = response.body else {
            await server.stop()
            return response
        }
        sessions.append(.init(identifier: identifier, server: server, transport: transport))
        if sessions.count > Self.limit {
            let expired = sessions.removeFirst()
            await expired.server.stop()
        }
        return response
    }
}
#endif
