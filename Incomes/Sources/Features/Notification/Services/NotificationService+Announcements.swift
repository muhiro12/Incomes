import MHPlatform
import SwiftUI
import UserNotifications

extension NotificationService {
    nonisolated static let reminderIdentifier = "incomes.announcement-reminder"
    static let reminderDateKey = "announcementDeliveryDate"
    static let idsKey = "announcementIDs"

    private var isApplicationInBackground: Bool {
        #if os(macOS)
        !NSApplication.shared.isActive
        #else
        UIApplication.shared.applicationState == .background
        #endif
    }

    func announcementCandidates(at date: Date) -> [MHAnnouncement] {
        remoteConfiguration.announcements.reminderCandidates(
            at: date,
            visible: remoteConfiguration.visibleAnnouncements
        )
    }

    func handleReminderTransition(departure: Date?) {
        guard permitsSystemRequests else {
            return
        }
        if departure != nil {
            suppressActivationReview = false
            paymentPermissionTask?.cancel()
        }
        let transition = departure ?? .now
        // Capture the unread set at departure, before awaiting system state.
        let ids = departure.map { Set(announcementCandidates(at: $0).map(\.id)) } ?? []
        let previous = reminderTask
        reminderRevision += 1
        let revision = reminderRevision
        #if os(iOS)
        if departure != nil, backgroundTask == .invalid {
            backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Announcement reminder") {
                self.reminderTask?.cancel()
                self.endReminderBackgroundTask()
            }
        }
        #endif
        reminderTask = Task {
            await previous?.value
            defer {
                if reminderRevision == revision {
                    reminderTask = nil
                    endReminderBackgroundTask()
                }
            }
            await replaceReminder(departure: departure, transition: transition, ids: ids, revision: revision)
            if departure == nil, revision == reminderRevision {
                await requestAnnouncementPermissionIfNeeded()
            }
        }
    }

    private func endReminderBackgroundTask() {
        #if os(iOS)
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
        #endif
    }

    private func replaceReminder(departure: Date?, transition: Date, ids: Set<String>, revision: Int) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        let authorized = AuthorizationState(status: settings.authorizationStatus) == .authorized
        let identifier = Self.reminderIdentifier
        let pending = await center.pendingNotificationRequests().contains { $0.identifier == identifier }
        let delivered = await center.deliveredNotifications().filter { $0.request.identifier == identifier }
        let deliveredIDs = delivered.flatMap { $0.request.content.userInfo[Self.idsKey] as? [String] ?? [] }
        let announcements = remoteConfiguration.announcements
        announcements.reconcileReservation(
            at: transition,
            isPending: pending,
            deliveredIDs: deliveredIDs
        )
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard let departure, authorized, revision == reminderRevision, !Task.isCancelled,
              isApplicationInBackground else {
            return
        }
        let notices = announcementCandidates(at: departure).filter { ids.contains($0.id) }
        let date = departure.addingTimeInterval(IncomesAnnouncements.reminderDelay)
        let interval = date.timeIntervalSinceNow
        guard let first = notices.first, interval > 0 else {
            return
        }
        let single = notices.count == 1
        let content = UNMutableNotificationContent()
        content.title = single ? first.title : String(localized: "Announcements")
        content.body = single ? first.body : String(localized: "You have unread announcements in Incomes.")
        content.sound = .default
        let url = MainNavigationOperations.preferredURL(for: .settingsAnnouncements(id: single ? first.id : nil))
        content.userInfo = NotificationRoutePayload.codec.encode(.init(routes: .init(defaultRouteURL: url)))
        content.userInfo[Self.reminderDateKey] = date.timeIntervalSinceReferenceDate
        content.userInfo[Self.idsKey] = notices.map(\.id)
        do {
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            try await center.add(.init(identifier: identifier, content: content, trigger: trigger))
            announcements.rememberReservation(ids: notices.map(\.id), date: date)
        } catch {
            notificationLogger.warning("announcement.reminder_schedule_failed")
        }
    }
}
