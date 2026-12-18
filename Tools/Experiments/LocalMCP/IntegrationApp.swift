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
        try await answerRequests(context: container.mainContext)
        guard let token = ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] else {
            return
        }
        access = IncomesLocalMCPAccess { token + "-new" }
        access.start(services)
        try await answerRequests(context: container.mainContext)
    }

    private func answerRequests(context: ModelContext) async throws {
        while access.isRunning {
            try await Task.sleep(for: .milliseconds(Self.pollMilliseconds))
            if let request = access.approval {
                if request.details.contains("stop-grant") {
                    access.stop()
                } else {
                    if request.details.contains("stale-write") {
                        try changePriority(in: context)
                    }
                    access.decide(!request.details.contains("deny-write"), for: request.id)
                }
            }
        }
    }

    private func changePriority(in context: ModelContext) throws {
        let models = try context.fetch(FetchDescriptor<Item>())
        guard let item = models.first else {
            throw CancellationError()
        }
        try item.modify(
            values: .init(
                date: item.localDate,
                content: item.content,
                income: item.income,
                outgo: item.outgo,
                category: item.category?.name ?? "",
                priority: item.priority + 1,
                ledgerIdentifier: item.ledgerIdentifier
            ),
            repeatID: item.repeatID
        )
        try context.save()
    }
}
