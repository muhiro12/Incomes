#if DEBUG
import SwiftUI

/// The disposable iOS build has no route to normal startup or a persistent store.
@main
struct SampleApp: App {
    var body: some Scene {
        WindowGroup {
            if IncomesLocalMCPProbe.shouldLaunch {
                IncomesLocalMCPProbe()
            } else {
                Text(verbatim: "Incomes MCP sample is inactive.")
            }
        }
    }
}
#endif
