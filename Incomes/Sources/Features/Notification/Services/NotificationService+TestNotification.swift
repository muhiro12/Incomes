import MHPlatform
import SwiftData
import UserNotifications

extension NotificationService {
    func sendTestNotification() {
        guard permitsSystemRequests else {
            return
        }
        let now = Date.now
        let triggerInterval: TimeInterval = 1
        let settings = currentNotificationSettings()
        let result: UpcomingPaymentTestNoticeResult
        do {
            result = try UpcomingPaymentOperations.testNotificationPresentation(
                context: modelContainer.mainContext,
                settings: settings,
                now: now,
                notifyDate: now.addingTimeInterval(triggerInterval)
            )
        } catch {
            logger.warning(
                "notification.test_skipped",
                metadata: IncomesLogging.metadata(
                    ("failure_reason", "operation_failed")
                )
            )
            return
        }

        guard case .presentation(let presentation) = result else {
            logSkippedTestNotification(result)
            return
        }

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: triggerInterval,
            repeats: false
        )
        let request = buildNotificationRequest(
            presentation: presentation,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
        logger.notice(
            "notification.test_scheduled",
            metadata: IncomesLogging.metadata(
                ("request_identifier_present", "true")
            )
        )
    }
}

private extension NotificationService {
    func logSkippedTestNotification(
        _ result: UpcomingPaymentTestNoticeResult
    ) {
        guard case .unavailable(let reason) = result else {
            return
        }

        logger.warning(
            "notification.test_skipped",
            metadata: IncomesLogging.metadata(
                ("failure_reason", reason.rawValue)
            )
        )
    }
}
