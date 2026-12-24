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

    private enum CodingKeys: String, CodingKey {
        case enabled
        case grants = "itemEditingGrants"
    }

    private struct PreviousSettings: Decodable {
        let enabled: Bool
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
        // Earlier prompts did not authorize editing or deletion. Keep only the switch.
        let previous = try? decoder.decode(PreviousSettings.self, from: data)
        return Self(enabled: previous?.enabled == true)
    }

    func save(to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListEncoder().encode(self)
        try data.write(to: file, options: .atomic)
    }
}
#endif
