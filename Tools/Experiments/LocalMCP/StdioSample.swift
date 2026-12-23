import AppKit
import Foundation
import SwiftData
import SwiftUI

/// Disposable entry point. Use the same relay, authorization and tools as the Mac app.
@main
@MainActor
enum StdioSample {
    private final class Clock {
        let approvalDelay: TimeInterval = 90
        var date = Date(timeIntervalSinceReferenceDate: 0)

        init(mode: String) {
            let day: TimeInterval = 86_400
            switch mode {
            case "temporary":
                date.addTimeInterval(-approvalDelay)
            case "expire":
                date.addTimeInterval(day - 1)
            case "allow":
                date.addTimeInterval(day)
            case "resume":
                let twoDays: TimeInterval = 172_800
                date.addTimeInterval(twoDays)
            default:
                break
            }
        }
    }

    static func main() async throws {
        guard Bundle.main.bundleIdentifier == "com.example.IncomesStdioSample",
              ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] == nil else {
            return
        }
        var arguments = CommandLine.arguments.dropFirst().makeIterator()
        let action = arguments.next()
        if action == "--mcp" {
            IncomesMCPSocket.relay()
        }
        guard action == "--host", let identifier = arguments.next(), let run = UUID(uuidString: identifier),
              let mode = arguments.next(), arguments.next() == nil else {
            return
        }

        let file = URL.applicationSupportDirectory.appending(path: "sample-\(run.uuidString).plist")
        let clock = Clock(mode: mode)
        let access = IncomesLocalMCPAccess(
            file: file,
            now: { clock.date },
            ask: { decision(for: $0, mode: mode, clock: clock) }
        )

        let container = try ModelContainerFactory.inMemory()
        guard container.configurations.allSatisfy({ configuration in
            configuration.isStoredInMemoryOnly && configuration.cloudKitContainerIdentifier == nil
        }) else {
            return
        }
        UserDefaults.standard.register(defaults: [IncomesUserDefaultsKeys.Standard.isSubscribeOn.rawValue: true])
        try SampleDataOperations.seedAndSave(context: container.mainContext, profile: .minimal)
        let platform = IncomesPlatformEnvironmentFactory.make(
            modelContainer: container,
            platformMode: .preview,
            logging: IncomesLogging.makePreviewBootstrap()
        )
        access.configure(platform)
        if mode == "deny" {
            try verifyFailedRevocation(file.appendingPathExtension("blocked"))
            guard !access.enabled else {
                return
            }
            access.enable()
        }
        guard access.enabled else {
            return
        }
        report("ready")
        try await control(access, file: file, clock: clock)
    }

    private static func decision(
        for prompt: IncomesLocalMCPAccess.Prompt,
        mode: String,
        clock: Clock
    ) -> IncomesLocalMCPAccess.Decision {
        switch prompt {
        case .ledger:
            report("ledger")
            return .deny
        case .client:
            report("prompt")
            if mode == "temporary" {
                clock.date.addTimeInterval(clock.approvalDelay)
                return .allowFor24Hours
            }
            return mode == "allow" ? .allow : .deny
        }
    }

    private static func control(_ access: IncomesLocalMCPAccess, file: URL, clock: Clock) async throws {
        for try await command in FileHandle.standardInput.bytes.lines {
            switch command {
            case "expire":
                clock.date.addTimeInterval(1)
            case "revoke":
                guard access.permissions.grants.count == 1, let client = access.permissions.grants.first?.client else {
                    return
                }
                access.revoke(client)
            case "disable":
                access.disable()
                guard !access.enabled, !IncomesMCPPermissions.load(from: file).enabled else {
                    return
                }
                try FileManager.default.removeItem(at: file)
            case "stop":
                return
            default:
                return
            }
            report("done")
        }
    }

    private static func verifyFailedRevocation(_ file: URL) throws {
        let client = IncomesMCPClient(identifier: "fixture", team: "SAMPLETEAM")
        let legacy: [String: Any] = [
            "enabled": true,
            "clients": [["identifier": client.identifier, "team": client.team]]
        ]
        try PropertyListSerialization.data(fromPropertyList: legacy, format: .binary, options: 0).write(to: file)
        let access = IncomesLocalMCPAccess(file: file)
        guard access.permissions.enabled,
              access.permissions.grants == [.init(client: client, expiresAt: nil)] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        access.revoke(client)
        try FileManager.default.removeItem(at: file)
        guard access.failed, access.permissions.grants.isEmpty else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    private static func report(_ message: String) {
        FileHandle.standardOutput.write(Data("\(message)\n".utf8))
    }
}
