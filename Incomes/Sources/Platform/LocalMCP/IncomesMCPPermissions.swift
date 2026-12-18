#if os(macOS)
import Foundation

/// Store local approvals outside the shared defaults and the ledger database.
struct IncomesMCPPermissions: Codable {
    #if DEBUG
    static let file = URL.applicationSupportDirectory.appending(path: "MCP-development.plist")
    #else
    static let file = URL.applicationSupportDirectory.appending(path: "MCP.plist")
    #endif

    var enabled = false
    var clients = [IncomesMCPClient]()

    static func load(from file: URL) -> Self {
        guard let data = try? Data(contentsOf: file),
              let stored = try? PropertyListDecoder().decode(Self.self, from: data) else {
            return Self()
        }
        return stored
    }

    func save(to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListEncoder().encode(self)
        try data.write(to: file, options: .atomic)
    }
}
#endif
