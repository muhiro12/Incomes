import SwiftData
import SwiftUI

/// Only the isolated test target copies this entry point into its build.
@main
struct IntegrationApp: App {
    private static let pollMilliseconds = 50
    @State private var access = IncomesLocalMCPAccess {
        ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] ?? UUID().uuidString
    }

    var body: some Scene {
        WindowGroup {
            Text(verbatim: "Incomes MCP integration test")
                .task {
                    do {
                        try await run()
                    } catch {
                        access.stop()
                    }
                }
        }
    }

    private func run() async throws {
        guard Bundle.main.bundleIdentifier == "com.example.IncomesMCPSample",
              ProcessInfo.processInfo.arguments.contains("--incomes-local-mcp-probe") else {
            return
        }
        // Enable the ledger-creation compatibility warning in this disposable host only.
        UserDefaults.standard.register(defaults: [IncomesUserDefaultsKeys.Standard.isSubscribeOn.rawValue: true])
        let container = try ModelContainerFactory.inMemory()
        let platform = IncomesPlatformEnvironmentFactory.make(
            modelContainer: container,
            platformMode: .preview,
            logging: IncomesLogging.makePreviewBootstrap()
        )
        let services = IncomesMCPInput.Services(
            context: container.mainContext,
            notificationService: platform.notificationService,
            logging: platform.logging,
            inbox: platform.routeInbox
        )
        access.start(services)
        try await answerRequests()
        guard let token = ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] else {
            return
        }
        access = IncomesLocalMCPAccess { token + "-new" }
        access.start(services)
        try await answerRequests()
    }

    private func answerRequests() async throws {
        let warning = String(localized: CreateLedgerIntent.warning)
        let requestsBeforeStop = 2
        var declined = 0
        while access.isRunning {
            try await Task.sleep(for: .milliseconds(Self.pollMilliseconds))
            if let request = access.approval {
                guard request.details == warning else {
                    throw CancellationError()
                }
                if declined == requestsBeforeStop {
                    access.stop()
                } else {
                    declined += 1
                    access.decide(false, for: request.id)
                }
            }
        }
    }
}
