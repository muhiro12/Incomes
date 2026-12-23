#if os(macOS)
import Foundation

/// Store local approvals outside the shared defaults and the ledger database.
struct IncomesMCPPermissions: Codable {
    struct Grant: Codable, Hashable {
        let client: IncomesMCPClient
        let expiresAt: Date?

        func isActive(at date: Date) -> Bool {
            guard let expiresAt else {
                return true
            }
            return date < expiresAt
        }
    }

    private struct Legacy: Decodable {
        let enabled: Bool
        let clients: [IncomesMCPClient]
    }

    #if DEBUG
    static let file = URL.applicationSupportDirectory.appending(path: "MCP-development.plist")
    #else
    static let file = URL.applicationSupportDirectory.appending(path: "MCP.plist")
    #endif

    var enabled = false
    var grants = [Grant]()

    static func load(from file: URL) -> Self {
        guard let data = try? Data(contentsOf: file) else {
            return Self()
        }
        let decoder = PropertyListDecoder()
        if let stored = try? decoder.decode(Self.self, from: data) {
            return stored
        }
        // Build 756 stored only permanent approvals. Keep timed grants out of its client list.
        guard let legacy = try? decoder.decode(Legacy.self, from: data), legacy.enabled else {
            return Self()
        }
        return Self(enabled: true, grants: legacy.clients.map { Grant(client: $0, expiresAt: nil) })
    }

    func save(to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListEncoder().encode(self)
        try data.write(to: file, options: .atomic)
    }
}
#endif
