#if os(macOS) && DEBUG
import Foundation
import SwiftUI

/// Exercises the native catalog without opening any persistent store.
struct IncomesLocalMCPProbe: View {
    private static let minimumTokenLength = 32

    static var shouldLaunch: Bool {
        ProcessInfo.processInfo.arguments.contains("--incomes-local-mcp-probe")
    }

    @State private var access = IncomesLocalMCPAccess {
        ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"] ?? UUID().uuidString
    }
    @State private var failed = false

    var body: some View {
        Text(verbatim: failed || access.failed ? "MCP probe failed" : "Incomes · In-memory MCP probe")
            .padding()
            .task {
                guard let token = ProcessInfo.processInfo.environment["INCOMES_MCP_TOKEN"],
                      token.utf8.count >= Self.minimumTokenLength else {
                    failed = true
                    return
                }
                do {
                    let platform = try IncomesSampleData.makePreviewContext(profile: .minimal)
                    access.start(.init(
                        context: platform.modelContainer.mainContext,
                        notificationService: platform.notificationService,
                        logging: platform.logging,
                        inbox: platform.routeInbox
                    ))
                } catch {
                    failed = true
                }
            }
            .onDisappear {
                access.stop()
            }
    }
}
#endif
