#if os(macOS)
import Foundation

/// Local to this sandbox. No TCP listener or app-group access is required.
nonisolated enum IncomesMCPSocket {
    private static let backlog: Int32 = 8
    private static let bufferSize = 16_384

    private static var path: String {
        #if DEBUG
        NSHomeDirectory() + "/.mcp-debug"
        #else
        NSHomeDirectory() + "/.mcp"
        #endif
    }

    static func listenForClients() throws -> Int32 {
        let descriptor = try makeSocket(listening: true)
        guard Darwin.listen(descriptor, backlog) == 0, fcntl(descriptor, F_SETFL, O_NONBLOCK) == 0 else {
            close(descriptor)
            throw CocoaError(.fileWriteUnknown)
        }
        return descriptor
    }

    /// Run before SwiftUI startup. Never initialize a second app or store.
    static func relay() -> Never {
        guard let descriptor = try? makeSocket(listening: false),
              IncomesMCPClient.matchesHost(descriptor) else {
            FileHandle.standardError.write(Data("Open Incomes and enable MCP in Settings.\n".utf8))
            exit(EXIT_FAILURE)
        }
        DispatchQueue.global().async {
            copy(from: STDIN_FILENO, to: descriptor)
            shutdown(descriptor, SHUT_WR)
        }
        copy(from: descriptor, to: STDOUT_FILENO)
        exit(EXIT_SUCCESS)
    }

    private static func makeSocket(listening: Bool) throws -> Int32 {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let name = path.utf8CString
        guard name.count <= MemoryLayout.size(ofValue: address.sun_path) else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        withUnsafeMutableBytes(of: &address.sun_path) { bytes in
            bytes.copyBytes(from: name.map { UInt8(bitPattern: $0) })
        }
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            throw CocoaError(.fileWriteUnknown)
        }
        if listening {
            unlink(path)
        }
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let status = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                listening ? bind(descriptor, address, size) : connect(descriptor, address, size)
            }
        }
        guard status == 0 else {
            close(descriptor)
            throw CocoaError(.fileWriteUnknown)
        }
        return descriptor
    }

    private static func copy(from input: Int32, to output: Int32) {
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        buffer.withUnsafeMutableBytes { bytes in
            guard let base = bytes.baseAddress else {
                return
            }
            while true {
                let count = read(input, base, bytes.count)
                if count < 0, errno == EINTR {
                    continue
                }
                guard count > 0 else {
                    return
                }
                var offset = 0
                while offset < count {
                    let written = write(output, base.advanced(by: offset), count - offset)
                    if written < 0, errno == EINTR {
                        continue
                    }
                    guard written > 0 else {
                        return
                    }
                    offset += written
                }
            }
        }
    }
}
#endif
