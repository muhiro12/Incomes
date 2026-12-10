import SwiftUI

struct IncomesAppRootView: View {
    let platformEnvironment: IncomesPlatformEnvironment

    var body: some View {
        ContentView()
            .incomesPlatformEnvironment(platformEnvironment)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                platformEnvironment.notificationService.handleReminderTransition(departure: .now)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                platformEnvironment.notificationService.handleReminderTransition(departure: nil)
            }
            .onAppear {
                if UIApplication.shared.applicationState == .active {
                    platformEnvironment.notificationService.handleReminderTransition(departure: nil)
                }
            }
    }
}
