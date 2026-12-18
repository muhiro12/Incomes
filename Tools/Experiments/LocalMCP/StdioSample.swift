import Foundation
import MCP
import Security
import SwiftData

/// Entry point of the disposable Mac target. Never start the regular app or its HTTP listener.
@main
@MainActor
final class StdioSample {
    /// Simulate a first approval and consume it on the next matching connection.
    /// Only the disposable sample makes this decision without asking a person.
    private enum SampleParentGrant {
        static func verify(_ run: UUID) throws {
            let file = URL.applicationSupportDirectory.appending(path: "stdio-\(run.uuidString)")
            let parent = getppid()
            var guest: SecCode?
            let attributes = [kSecGuestAttributePid as String: parent] as CFDictionary
            guard parent > 1,
                  SecCodeCopyGuestWithAttributes(nil, attributes, [], &guest) == errSecSuccess,
                  let guest else {
                throw MCPError.invalidRequest("Unknown parent.")
            }

            if FileManager.default.fileExists(atPath: file.path) {
                let data = try Data(contentsOf: file)
                var saved: SecRequirement?
                guard SecRequirementCreateWithData(data as CFData, [], &saved) == errSecSuccess,
                      let saved,
                      SecCodeCheckValidity(guest, [], saved) == errSecSuccess,
                      getppid() == parent else {
                    throw MCPError.invalidRequest("Different parent signature.")
                }
                try FileManager.default.removeItem(at: file)
                return
            }

            let data = try simulatedApproval(for: guest)
            guard getppid() == parent else {
                throw MCPError.invalidRequest("Parent changed.")
            }
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            try data.write(to: file, options: .withoutOverwriting)
        }

        private static func simulatedApproval(for guest: SecCode) throws -> Data {
            let rule = "anchor apple generic and identifier codex and certificate leaf[subject.OU] exists"
            var requirement: SecRequirement?
            var code: SecStaticCode?
            var designated: SecRequirement?
            var data: CFData?
            guard SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess,
                  let requirement,
                  SecCodeCheckValidity(guest, [], requirement) == errSecSuccess,
                  SecCodeCopyStaticCode(guest, [], &code) == errSecSuccess,
                  let code,
                  SecCodeCopyDesignatedRequirement(code, [], &designated) == errSecSuccess,
                  let designated,
                  SecRequirementCopyData(designated, [], &data) == errSecSuccess,
                  let data else {
                throw MCPError.invalidRequest("No sample approval.")
            }
            return data as Data
        }
    }

    private let run: UUID
    private var environment: IncomesPlatformEnvironment?

    private init(run: UUID) {
        self.run = run
    }

    static func main() async throws {
        var arguments = CommandLine.arguments.dropFirst().makeIterator()
        guard Bundle.main.bundleIdentifier == "com.example.IncomesStdioSample",
              arguments.next() == "--stdio",
              let identifier = arguments.next(),
              let run = UUID(uuidString: identifier),
              arguments.next() == nil,
              ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] == nil else {
            return
        }

        let sample = StdioSample(run: run)
        let server = Server(name: "incomes-stdio-sample", version: "0.1.0")
        for action in IncomesMCPAction.catalog {
            await server.addTool(action.tool) { arguments, _ in
                try await .text(sample.call(action, arguments: arguments))
            }
        }
        try await server.start(transport: StdioTransport())
        try await server.waitUntilFinished()
    }

    private func call(_ action: IncomesMCPAction, arguments: [String: MCP.Value]) async throws -> String {
        guard action.access == .read,
              action.name == "get_ledger_balance" || action.name == "get_all_items_count" else {
            throw MCPError.invalidRequest("This sample permits balance and count reads only.")
        }
        let platform = try sampleEnvironment()
        let input = try IncomesMCPInput(
            services: .init(
                context: platform.modelContainer.mainContext,
                notificationService: platform.notificationService,
                logging: platform.logging,
                inbox: platform.routeInbox
            ),
            access: IncomesLocalMCPAccess(),
            fields: action.fields,
            arguments: arguments
        )
        return try await IncomesMCPOutput.encode(action.execute(input))
    }

    private func sampleEnvironment() throws -> IncomesPlatformEnvironment {
        if let environment {
            return environment
        }
        try SampleParentGrant.verify(run)
        let container = try ModelContainerFactory.inMemory()
        guard container.configurations.allSatisfy({ configuration in
            configuration.isStoredInMemoryOnly && configuration.cloudKitContainerIdentifier == nil
        }) else {
            throw MCPError.internalError("Expected an isolated in-memory store.")
        }
        try SampleDataOperations.seedAndSave(context: container.mainContext, profile: .minimal)
        let platform = IncomesPlatformEnvironmentFactory.make(
            modelContainer: container,
            platformMode: .preview,
            logging: IncomesLogging.makePreviewBootstrap()
        )
        environment = platform
        FileHandle.standardError.write(Data("Incomes sample opened\n".utf8))
        return platform
    }
}
