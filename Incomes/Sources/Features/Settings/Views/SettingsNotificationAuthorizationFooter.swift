import SwiftUI

/// Explains what the current notification permission means for reminders.
struct SettingsNotificationAuthorizationFooter: View {
    let authorizationState: NotificationService.AuthorizationState

    var body: some View {
        switch authorizationState {
        case .authorized:
            Text("Notifications are enabled and will follow your in-app schedule.")
        case .denied:
            Text("Notifications are currently denied in iOS Settings.")
        case .notDetermined:
            Text("Choose whether to allow notifications from Incomes.")
        }
    }
}
