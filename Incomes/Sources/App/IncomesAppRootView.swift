import MHPlatform
import SwiftUI

struct IncomesAppRootView: View {
    let platformEnvironment: IncomesPlatformEnvironment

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
            #if os(macOS) && DEBUG
            .defaultAppStorage(MHUserDefaultsSelection.incomes.resolveUserDefaults())
            #endif
            .onReceive(NotificationCenter.default.publisher(for: departure)) { _ in
                platformEnvironment.notificationService.handleReminderTransition(departure: .now)
            }
            .onReceive(NotificationCenter.default.publisher(for: activation)) { _ in
                platformEnvironment.notificationService.handleReminderTransition(departure: nil)
            }
            .onAppear {
                if platformEnvironment.notificationService.isApplicationActive {
                    platformEnvironment.notificationService.handleReminderTransition(departure: nil)
                }
            }
    }
}
