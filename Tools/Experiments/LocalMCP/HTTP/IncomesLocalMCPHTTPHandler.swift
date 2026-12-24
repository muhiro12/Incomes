import Foundation
import MCP
@preconcurrency import NIOCore
import NIOHTTP1

/// Adapts NIO's parsed requests to the SDK. Serve one bounded request per connection.
nonisolated final class IncomesLocalMCPHTTPHandler: ChannelInboundHandler, @unchecked Sendable {
    typealias InboundIn = HTTPServerRequestPart
    typealias OutboundOut = HTTPServerResponsePart

    private static let maximumBodySize = 32_768

    // A complete .incomes import may include a 32 MiB file encoded as base64.
    private static let maximumImportSize = 47_185_920

    private let token: String
    private let respond: @Sendable (HTTPRequest) async -> HTTPResponse
    private var head: HTTPRequestHead?
    private var body = ByteBuffer()
    private var task: Task<Void, Never>?

    init(token: String, respond: @escaping @Sendable (HTTPRequest) async -> HTTPResponse) {
        self.token = token
        self.respond = respond
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        guard task == nil else {
            return
        }
        switch unwrapInboundIn(data) {
        case .head(let head):
            self.head = head
        case .body(var buffer):
            let authenticated = head?.headers["authorization"] == ["Bearer \(token)"]
            let limit = authenticated ? Self.maximumImportSize : Self.maximumBodySize
            guard body.readableBytes + buffer.readableBytes <= limit else {
                context.close(promise: nil)
                return
            }
            body.writeBuffer(&buffer)
        case .end:
            guard let head else {
                context.close(promise: nil)
                return
            }
            let request = HTTPRequest(
                method: head.method.rawValue,
                headerFields: Array(head.headers),
                body: body.readableBytes > 0 ? Data(body.readableBytesView) : nil,
                path: head.uri
            )
            nonisolated(unsafe) let context = context
            task = Task {
                let response = await response(for: request, head: head)
                do {
                    try await write(response, version: head.version, context: context)
                } catch {
                    context.eventLoop.execute {
                        context.close(promise: nil)
                    }
                }
            }
        }
    }

    func channelInactive(context: ChannelHandlerContext) {
        task?.cancel()
        context.fireChannelInactive()
    }

    private func response(for request: HTTPRequest, head: HTTPRequestHead) async -> HTTPResponse {
        guard request.path == "/mcp" else {
            return .error(statusCode: Int(HTTPResponseStatus.notFound.code), .invalidRequest("Not found"))
        }
        guard head.headers["authorization"] == ["Bearer \(token)"] else {
            return .error(statusCode: Int(HTTPResponseStatus.unauthorized.code), .invalidRequest("Unauthorized"))
        }
        guard head.method == .POST || head.method == .DELETE else {
            return .error(
                statusCode: Int(HTTPResponseStatus.methodNotAllowed.code),
                .invalidRequest("No standalone event stream")
            )
        }
        return await respond(request)
    }

    private func write(
        _ response: HTTPResponse,
        version: HTTPVersion,
        context: ChannelHandlerContext
    ) async throws {
        nonisolated(unsafe) let context = context
        var headers = HTTPHeaders(Array(response.headers))
        headers.replaceOrAdd(name: "Connection", value: "close")
        let responseHead = HTTPResponseHead(
            version: version,
            status: .init(statusCode: response.statusCode),
            headers: headers
        )
        let send: @Sendable (HTTPServerResponsePart) async throws -> Void = { part in
            let future = context.eventLoop.flatSubmit {
                context.writeAndFlush(self.wrapOutboundOut(part))
            }
            try await future.get()
        }
        try await send(.head(responseHead))
        switch response.body {
        case .empty:
            break
        case .data(let data):
            try await send(.body(.byteBuffer(.init(bytes: data))))
        case .stream(let stream):
            for try await chunk in stream {
                try await send(.body(.byteBuffer(.init(bytes: chunk))))
            }
        }
        try await send(.end(nil))
        context.eventLoop.execute {
            context.close(promise: nil)
        }
    }
}
