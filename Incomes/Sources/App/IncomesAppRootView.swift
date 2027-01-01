import MHPlatform
import SwiftUI

struct IncomesAppRootView: View {
    let platformEnvironment: IncomesPlatformEnvironment

    #if os(iOS)
    @State private var shareActivationRefreshTask: Task<Void, Never>?
    #endif

    #if os(macOS)
    private let departure = NSApplication.didResignActiveNotification
    private let activation = NSApplication.didBecomeActiveNotification
    #else
    private let departure = UIApplication.didEnterBackgroundNotification
    private let activation = UIApplication.didBecomeActiveNotification
    #endif

    var body: some View {
        ContentView()
            .incomesPlatformEnvironment(platformEnvironment)
            .onReceive(NotificationCenter.default.publisher(for: departure)) { _ in
                platformEnvironment.notificationService.handleReminderTransition(departure: .now)
                #if os(iOS)
                shareActivationRefreshTask?.cancel()
                #endif
            }
            .onReceive(NotificationCenter.default.publisher(for: activation)) { _ in
                platformEnvironment.notificationService.handleReminderTransition(departure: nil)
                #if os(iOS)
                refreshOwnerEffectsAfterActivation()
                #endif
            }
            .onAppear {
                if platformEnvironment.notificationService.isApplicationActive {
                    platformEnvironment.notificationService.handleReminderTransition(departure: nil)
                }
            }
    }
}

#if os(iOS)
private extension IncomesAppRootView {
    /// The Share Extension may commit while the app is inactive. Reuse the
    /// existing owner notification/Watch effects without resetting its store
    /// or changing any pending editor ownership.
    func refreshOwnerEffectsAfterActivation() {
        guard platformEnvironment.notificationService.permitsSystemRequests else {
            return
        }
        shareActivationRefreshTask?.cancel()
        shareActivationRefreshTask = Task { @MainActor in
            await IncomesMutationWorkflow.refreshNotificationSchedule(
                notificationService: platformEnvironment.notificationService
            )
            guard !Task.isCancelled else {
                return
            }
            PhoneWatchBridge.shared.requestSnapshotRefresh()
        }
    }
}
#endif
