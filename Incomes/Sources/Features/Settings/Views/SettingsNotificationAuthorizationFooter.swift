import SwiftUI

/// Explains what the current notification permission means for reminders.
struct SettingsNotificationAuthorizationFooter: View {
    let authorizationPresentation: SettingsScreenModel.AuthorizationPresentation

    var body: some View {
        switch authorizationPresentation {
        case .authorized:
            Text("Notifications are enabled and will follow your in-app schedule.")
        case .denied:
            Text("Notifications are currently denied in iOS Settings.")
        case .notDetermined:
            Text("Choose whether to allow notifications from Incomes.")
        }
    }
}
