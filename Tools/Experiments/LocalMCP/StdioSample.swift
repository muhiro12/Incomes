import AppKit
import Foundation
import SwiftData
import SwiftUI

/// Disposable entry point. Use the same relay, authorization and tools as the Mac app.
@main
@MainActor
enum StdioSample {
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
        let access = IncomesLocalMCPAccess(file: file) { title, _ in
            if title == String(localized: CreateLedgerIntent.title) {
                report("ledger")
                return false
            }
            report("prompt")
            return mode == "allow"
        }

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
        try await control(access, file: file)
    }

    private static func control(_ access: IncomesLocalMCPAccess, file: URL) async throws {
        for try await command in FileHandle.standardInput.bytes.lines {
            switch command {
            case "revoke":
                guard let client = access.permissions.clients.first else {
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
        try IncomesMCPPermissions(enabled: true, clients: [client]).save(to: file)
        let access = IncomesLocalMCPAccess(file: file)
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        access.revoke(client)
        try FileManager.default.removeItem(at: file)
        guard access.failed, access.permissions.clients.isEmpty else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    private static func report(_ message: String) {
        FileHandle.standardOutput.write(Data("\(message)\n".utf8))
    }
}
