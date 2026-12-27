#if DEBUG
import Foundation

/// Debug-only launch options used to verify startup paths without touching a store.
enum IncomesStartupDebugOptions {
    private struct SimulatedFailure: Error {}

    /// Set to false and rebuild to create an empty development database.
    /// Existing data is preserved regardless of this setting.
    static let automaticallySeedsSampleData = true

    /// Throws when the launch arguments request a failure for `phase`.
    static func failIfRequested(phase: IncomesStartupFailurePhase) throws {
        let argument = "--incomes-ui-smoke-fail-startup=\(phase.rawValue)"
        guard ProcessInfo.processInfo.arguments.contains(argument) else {
            return
        }
        throw SimulatedFailure()
    }
}
#endif
