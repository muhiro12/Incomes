import SwiftUI

struct SettingsNotificationSection: View {
    @Binding var notificationSettings: NotificationSettings
    @AppStorage(\.announcementNotifications)
    private var announcementNotifications: Bool
    @State private var isPermissionAlertPresented = false

    let authorizationState: NotificationService.AuthorizationState
    let sendTestNotification: () -> Void
    let openSystemSettings: () -> Void
    let requestPermission: () async -> Void

    init(
        notificationSettings: Binding<NotificationSettings>,
        authorizationState: NotificationService.AuthorizationState,
        sendTestNotification: @escaping () -> Void,
        openSystemSettings: @escaping () -> Void,
        requestPermission: @escaping () async -> Void
    ) {
        _notificationSettings = notificationSettings
        self.authorizationState = authorizationState
        self.sendTestNotification = sendTestNotification
        self.openSystemSettings = openSystemSettings
        self.requestPermission = requestPermission
    }
}

extension SettingsNotificationSection {
    @ViewBuilder var body: some View {
        Section {
            Toggle("Upcoming payments", isOn: effective($notificationSettings.isEnabled))
            Toggle("Announcements", isOn: effective($announcementNotifications))
        } footer: {
            SettingsNotificationAuthorizationFooter(authorizationState: authorizationState)
        }
        .alert("Allow notifications for Incomes?", isPresented: $isPermissionAlertPresented) {
            Button("Open Notification Settings", action: openSystemSettings)
            Button("Cancel", role: .cancel) {
                // Dismiss without changing either preference.
            }
        } message: {
            Text("In iOS Settings, go to Notifications > Incomes and turn on Allow Notifications.")
        }

        if authorizationState == .authorized, notificationSettings.isEnabled {
            Section {
                SettingsNotificationDetailsRows(notificationSettings: $notificationSettings)
                Button(action: sendTestNotification) {
                    Label("Send test notification", systemImage: "bell.badge")
                }
                .accessibilityHint(Text("Sends a test notification with the current settings."))
            } header: {
                Text("Notification Criteria")
            } footer: {
                Text("Notifications use the default ledger.")
            }
        }
    }

    private func effective(_ saved: Binding<Bool>) -> Binding<Bool> {
        .init {
            authorizationState == .authorized && saved.wrappedValue
        } set: { enabled in
            switch authorizationState {
            case .authorized:
                saved.wrappedValue = enabled
            case .denied:
                isPermissionAlertPresented = true
            case .notDetermined:
                Task { await requestPermission() }
            }
        }
    }
}

#Preview("Authorized", traits: .modifier(IncomesSampleData())) {
    Form {
        SettingsNotificationSection(
            notificationSettings: .constant(.init()),
            authorizationState: .authorized,
            sendTestNotification: { /* Preview */ },
            openSystemSettings: { /* Preview */ },
            requestPermission: { /* Preview */ }
        )
    }
}

#Preview("Denied", traits: .modifier(IncomesSampleData())) {
    Form {
        SettingsNotificationSection(
            notificationSettings: .constant(.init()),
            authorizationState: .denied,
            sendTestNotification: { /* Preview */ },
            openSystemSettings: { /* Preview */ },
            requestPermission: { /* Preview */ }
        )
    }
}
