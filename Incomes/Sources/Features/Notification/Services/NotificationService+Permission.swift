import MHPlatform
import SwiftUI
import UserNotifications

extension NotificationService {
    private static let paymentPromptDelaySeconds = 2

    var isApplicationActive: Bool {
        #if os(macOS)
        NSApplication.shared.isActive
        #else
        UIApplication.shared.applicationState == .active
        #endif
    }

    func requestSettingsPermissionIfNeeded() async {
        await requestPermissionIfNeeded { true }
    }

    func requestAnnouncementPermissionIfNeeded() async {
        guard authorizationState == .notDetermined else {
            return
        }
        await requestPermissionIfNeeded {
            !self.announcementCandidates(at: .now).isEmpty
        }
    }

    /// Delay outside the save workflow so the form can dismiss immediately.
    func schedulePaymentPermissionIfNeeded() -> Bool {
        guard !requestingPermission else {
            return true
        }
        guard isEligibleForPaymentPermission else {
            return false
        }
        paymentPermissionTask?.cancel()
        paymentPermissionTask = Task {
            try? await Task.sleep(for: .seconds(Self.paymentPromptDelaySeconds))
            guard !Task.isCancelled, isEligibleForPaymentPermission else {
                return
            }
            await requestPermissionIfNeeded { self.isEligibleForPaymentPermission }
        }
        return true
    }
}

private extension NotificationService {
    var isEligibleForPaymentPermission: Bool {
        guard authorizationState == .notDetermined, isApplicationActive else {
            return false
        }
        return (try? UpcomingPaymentOperations.canRequestPermission(
            context: modelContainer.mainContext,
            settings: currentNotificationSettings()
        )) == true
    }

    func requestPermissionIfNeeded(when eligible: () -> Bool) async {
        guard permitsSystemRequests, !requestingPermission else {
            return
        }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        authorizationState = .init(status: settings.authorizationStatus)
        guard authorizationState == .notDetermined, !requestingPermission,
              isApplicationActive, !Task.isCancelled, eligible() else {
            return
        }
        requestingPermission = true
        suppressActivationReview = true
        defer { requestingPermission = false }
        do {
            _ = try await center.requestAuthorization(
                options: [.badge, .sound, .alert, .carPlay, .providesAppNotificationSettings]
            )
        } catch {
            notificationLogger.warning("notification.authorization_request_failed")
        }
        await register()
    }
}
