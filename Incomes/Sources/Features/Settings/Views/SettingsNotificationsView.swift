import MHPlatform
import SwiftUI

struct SettingsNotificationsView: View {
    @Environment(NotificationService.self)
    private var notificationService
    @Environment(\.scenePhase)
    private var scenePhase
    @AppStorage(\.notificationSettings, default: .init())
    private var notificationSettings: NotificationSettings

    var body: some View {
        Form {
            SettingsNotificationSection(
                notificationSettings: notificationSettingsBinding,
                authorizationState: notificationService.authorizationState,
                sendTestNotification: {
                    notificationService.sendTestNotification()
                },
                openSystemSettings: openSystemSettings,
                requestPermission: notificationService.requestSettingsPermissionIfNeeded
            )
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await notificationService.refreshAuthorizationStatus()
            if notificationService.authorizationState == .notDetermined {
                await notificationService.requestSettingsPermissionIfNeeded()
            }
        }
        .navigationTitle("Push notification settings")
        .incomesInlineNavigationTitle()
    }
}

private extension SettingsNotificationsView {
    var notificationSettingsBinding: Binding<NotificationSettings> {
        .init(
            get: {
                notificationSettings
            },
            set: { newSettings in
                guard newSettings != notificationSettings else {
                    return
                }

                notificationSettings = newSettings
                Task {
                    await SettingsActionCoordinator.refreshNotifications(
                        notificationService: notificationService
                    )
                }
            }
        )
    }

    func openSystemSettings() {
        #if os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
        #else
        guard let settingsURL = URL(string: UIApplication.openNotificationSettingsURLString) else {
            return
        }
        UIApplication.shared.open(settingsURL)
        #endif
    }
}

extension View {
    func notificationSettingsSheet(isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            NavigationStack {
                SettingsNotificationsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            CloseButton()
                        }
                    }
            }
            .incomesSheetPresentation()
        }
    }
}
