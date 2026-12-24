#if os(macOS)
import Foundation
import Security

/// The same Developer ID team and signing identifier must match on every connection.
nonisolated struct IncomesMCPClient: Codable, Hashable, Sendable {
    private static let developerID = """
        anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists \
        and certificate leaf[field.1.2.840.113635.100.6.1.13] exists
        """

    let identifier: String
    let team: String

    static func matchesHost(_ socket: Int32) -> Bool {
        peerProcess(socket) != nil
    }

    static func identify(_ socket: Int32) -> Self? {
        guard let relay = peerProcess(socket), let parent = parentProcess(relay),
              let code = guest([kSecGuestAttributePid as String: parent]) else {
            return nil
        }
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(developerID as CFString, [], &requirement) == errSecSuccess,
              let requirement,
              SecCodeCheckValidity(code, [], requirement) == errSecSuccess,
              parentProcess(relay) == parent else {
            return nil
        }
        let info = signingInfo(code)
        guard let flags = info[kSecCodeInfoFlags as String] as? UInt32,
              flags & SecCodeSignatureFlags.runtime.rawValue != 0,
              let identifier = info[kSecCodeInfoIdentifier as String] as? String,
              let team = info[kSecCodeInfoTeamIdentifier as String] as? String,
              identifier.wholeMatch(of: /[A-Za-z0-9._-]{1,160}/) != nil,
              team.wholeMatch(of: /[A-Z0-9]{10}/) != nil,
              parentProcess(relay) == parent else {
            return nil
        }
        return Self(identifier: identifier, team: team)
    }

    private static func parentProcess(_ pid: pid_t) -> pid_t? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout.size(ofValue: info))
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_ppid > 1 else {
            return nil
        }
        return pid_t(info.pbi_ppid)
    }

    /// Bind the local socket to another instance of this exact executable.
    private static func peerProcess(_ socket: Int32) -> pid_t? {
        var token = audit_token_t()
        var size = socklen_t(MemoryLayout.size(ofValue: token))
        guard getsockopt(socket, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) == 0 else {
            return nil
        }
        let data = withUnsafeBytes(of: &token) { Data($0) }
        var host: SecCode?
        var pid = pid_t()
        size = socklen_t(MemoryLayout.size(ofValue: pid))
        guard let peer = guest([kSecGuestAttributeAudit as String: data]),
              getsockopt(socket, SOL_LOCAL, LOCAL_PEERPID, &pid, &size) == 0,
              SecCodeCopySelf([], &host) == errSecSuccess, let host,
              let hash = signingInfo(host)[kSecCodeInfoUnique as String] as? Data,
              signingInfo(peer)[kSecCodeInfoUnique as String] as? Data == hash else {
            return nil
        }
        return pid
    }

    private static func guest(_ attributes: [String: Any]) -> SecCode? {
        var guest: SecCode?
        guard SecCodeCopyGuestWithAttributes(nil, attributes as CFDictionary, [], &guest) == errSecSuccess,
              let guest, SecCodeCheckValidity(guest, [], nil) == errSecSuccess else {
            return nil
        }
        return guest
    }

    private static func signingInfo(_ code: SecCode) -> [String: Any] {
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        var signingCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &signingCode) == errSecSuccess, let signingCode,
              SecCodeCopySigningInformation(signingCode, flags, &info) == errSecSuccess else {
            return [:]
        }
        return info as? [String: Any] ?? [:]
    }
}
#endif
