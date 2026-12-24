import AppKit
import Foundation
import MHPlatform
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
        if mode == "lapse" {
            _ = try LedgerOperations.create(context: container.mainContext, name: "Extra")
        }
        let platform = IncomesPlatformEnvironmentFactory.make(
            modelContainer: container,
            platformMode: .preview,
            logging: IncomesLogging.makePreviewBootstrap()
        )
        access.configure(platform)
        if mode == "deny" {
            try await verifyCancelledIntents(platform)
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
            case "lapse":
                let key = IncomesUserDefaultsKeys.Standard.isSubscribeOn.rawValue
                UserDefaults.standard.register(defaults: [key: false])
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

    private static func verifyCancelledIntents(_ platform: IncomesPlatformEnvironment) async throws {
        let container = platform.modelContainer
        let context = container.mainContext
        guard let model = try ItemQueryOperations.items(context: context).first else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let item = try ItemEntity.make(from: model)
        let update = UpdateItemIntent()
        update.modelContainer = container
        update.notificationService = platform.notificationService
        update.logging = platform.logging
        update.item = item
        update.content = "Cancelled change"
        do {
            _ = try await update.perform { throw CancellationError() }
            throw CocoaError(.fileWriteUnknown)
        } catch is CancellationError {
            _ = try item.reviewedItem(in: ModelContext(container))
        }
        let deletion = DeleteItemIntent()
        deletion.modelContainer = container
        deletion.notificationService = platform.notificationService
        deletion.logging = platform.logging
        deletion.item = item
        do {
            _ = try await deletion.perform { throw CancellationError() }
            throw CocoaError(.fileWriteUnknown)
        } catch is CancellationError {
            _ = try item.reviewedItem(in: ModelContext(container))
        }
        let initialCount = try ItemQueryOperations.allItemsCount(context: context)
        do {
            _ = try await deletion.perform {
                _ = try ItemDeletionOperations.deleteAndSaveWithOutcome(context: context, item: model)
            }
            throw CocoaError(.fileWriteUnknown)
        } catch let error as MHMutationWorkflowError {
            guard error == .operation(ItemMutationError.targetsChanged.localizedDescription),
                  try ItemQueryOperations.allItemsCount(context: context) == initialCount - 1 else {
                throw CocoaError(.fileWriteUnknown)
            }
        }
        guard !context.hasChanges else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    private static func verifyFailedRevocation(_ file: URL) throws {
        let client = IncomesMCPClient(identifier: "fixture", team: "SAMPLETEAM")
        let identity = ["identifier": client.identifier, "team": client.team]
        let previous: [[String: Any]] = [
            ["enabled": true, "clients": [identity]],
            ["enabled": true, "grants": [["client": identity], ["client": identity, "expiresAt": Date.distantFuture]]]
        ]
        for settings in previous {
            try PropertyListSerialization.data(fromPropertyList: settings, format: .binary, options: 0).write(to: file)
            let migrated = IncomesMCPPermissions.load(from: file)
            guard migrated.enabled, migrated.grants.isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        let approved = IncomesMCPPermissions(enabled: true, grants: [.init(client: client, expiresAt: nil)])
        try approved.save(to: file)
        let access = IncomesLocalMCPAccess(file: file)
        guard access.permissions.grants == approved.grants else {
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
