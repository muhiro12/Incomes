import MHDesign
import SwiftUI

struct SettingsNotificationSection: View {
    @Binding private var notificationSettings: NotificationSettings

    private let isNotificationEnabled: Bool
    private let authorizationPresentation: SettingsScreenModel.AuthorizationPresentation
    private let sendTestNotification: () -> Void
    private let openSystemSettings: () -> Void

    init(
        notificationSettings: Binding<NotificationSettings>,
        isNotificationEnabled: Bool,
        authorizationPresentation: SettingsScreenModel.AuthorizationPresentation,
        sendTestNotification: @escaping () -> Void,
        openSystemSettings: @escaping () -> Void
    ) {
        _notificationSettings = notificationSettings
        self.isNotificationEnabled = isNotificationEnabled
        self.authorizationPresentation = authorizationPresentation
        self.sendTestNotification = sendTestNotification
        self.openSystemSettings = openSystemSettings
    }
}

extension SettingsNotificationSection {
    @ViewBuilder var body: some View {
        Section {
            Toggle("Enable push notifications", isOn: $notificationSettings.isEnabled)
            SettingsNotificationAuthorizationRows(
                authorizationPresentation: authorizationPresentation,
                openSystemSettings: openSystemSettings
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("Notifications use the default ledger.")
                SettingsNotificationAuthorizationFooter(
                    authorizationPresentation: authorizationPresentation
                )
            }
        }

        if isNotificationEnabled {
            Section("Notification Criteria") {
                SettingsNotificationDetailsRows(notificationSettings: $notificationSettings)
            }
            Section {
                Button(action: sendTestNotification) {
                    Label("Send test notification", systemImage: "bell.badge")
                }
                .accessibilityHint(Text("Sends a test notification with the current settings."))
            }
        }
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    NavigationStack {
        List {
            SettingsNotificationSection(
                notificationSettings: .constant(.init()),
                isNotificationEnabled: true,
                authorizationPresentation: .authorized,
                sendTestNotification: {
                    // no-op
                },
                openSystemSettings: {
                    // no-op
                }
            )
        }
    }
}

#Preview("Denied", traits: .modifier(IncomesSampleData())) {
    NavigationStack {
        List {
            SettingsNotificationSection(
                notificationSettings: .constant(.init()),
                isNotificationEnabled: true,
                authorizationPresentation: .denied,
                sendTestNotification: {
                    // no-op
                },
                openSystemSettings: {
                    // no-op
                }
            )
        }
    }
}
