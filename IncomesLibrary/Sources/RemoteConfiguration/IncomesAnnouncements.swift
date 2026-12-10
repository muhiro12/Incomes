import Foundation
import MHPlatformCore
import Observation

/// Presents the current feed and remembers notices seen on this device.
@preconcurrency
@MainActor
@Observable
public final class IncomesAnnouncements {
    private struct PublishedItem: Decodable {
        let id: String
    }

    private struct PublishedFeed: Decodable {
        let items: [PublishedItem]
    }

    /// Remind around the next day's usage time, within the feed's 24-hour lifetime.
    public static let reminderDelay: TimeInterval = 82_800

    private static let maximumAge: TimeInterval = 86_400

    /// Supplies localized announcements within the current visibility and freshness windows.
    public let store = makeStore()

    /// Invoked after the validated feed and read history have been reconciled.
    @ObservationIgnored public var didReceivePublication: (() -> Void)?

    private let preferences: MHPreferenceStore?
    private var delivery: AnnouncementDeliveryState
    private var readIDs: Set<String>
    @ObservationIgnored private var publishedIDs = Set<String>()

    /// Omit preferences for an isolated, in-memory preview.
    public init(preferences: MHPreferenceStore? = nil) {
        self.preferences = preferences
        delivery = preferences?.codable(for: \.announcementDelivery) ?? .init()
        readIDs = preferences?.codable(for: \.readAnnouncementIDs) ?? []
    }

    /// Creates a fresh in-memory store for the app or an isolated preview.
    public static func makeStore() -> MHAnnouncementStore {
        .init(maximumAge: maximumAge)
    }

    /// Reconciles device-local read history with a validated publication.
    public func receive(_ response: MHRemoteConfigResponse<MHRemoteConfigSection<MHAnnouncementFeed>>) {
        defer { didReceivePublication?() }
        store.receive(response)
        switch response.value {
        case let .value(feed):
            // The shared feed exposes filtered notices and its complete Codable wire representation.
            guard let data = try? JSONEncoder().encode(feed),
                  let publication = try? JSONDecoder().decode(PublishedFeed.self, from: data) else {
                publishedIDs = []
                return
            }
            publishedIDs = Set(publication.items.map(\.id))
        case .missing:
            publishedIDs = []
        case .invalid:
            publishedIDs = []
            return
        }
        updateReadIDs(readIDs.intersection(publishedIDs))
    }

    /// Counts visible notices whose body has not yet appeared on this device.
    public func unreadCount(in visibleAnnouncements: [MHAnnouncement]) -> Int {
        visibleAnnouncements.count { !readIDs.contains($0.id) }
    }

    /// Records a visible body while its notice still belongs to the current publication.
    public func markAsRead(_ id: String) {
        guard publishedIDs.contains(id), !readIDs.contains(id) else {
            return
        }
        updateReadIDs(readIDs.union([id]))
    }

    /// Returns unread notices visible both at departure and at the expected delivery time.
    public func reminderCandidates(
        at departure: Date,
        visible: (Date) -> [MHAnnouncement]
    ) -> [MHAnnouncement] {
        guard preferences?.bool(for: \.announcementNotifications) == true else {
            return []
        }
        let coveredIDs = delivery.notifiedIDs.union(delivery.inferredDelivery?.ids ?? [])
        let ids = Set(visible(departure).map(\.id))
        return visible(departure.addingTimeInterval(Self.reminderDelay)).filter { notice in
            ids.contains(notice.id) && publishedIDs.contains(notice.id) && !readIDs.contains(notice.id)
                && !coveredIDs.contains(notice.id)
        }
    }

    /// Persist only after the system accepts a request.
    public func rememberReservation(ids: [String], date: Date) {
        delivery.reservation = .init(ids: ids, date: date)
        preferences?.setCodable(delivery, for: \.announcementDelivery)
    }

    /// A tap provides evidence even if the system has already removed the delivered notification.
    public func recordDelivery(ids: [String]) {
        delivery.notifiedIDs.formUnion(ids)
        preferences?.setCodable(delivery, for: \.announcementDelivery)
    }

    /// The system calls the delegate instead of presenting a reminder while the app is active.
    public func suppressForegroundReservation(date: Date) {
        if delivery.reservation?.date == date {
            delivery.reservation = nil
        } else if delivery.inferredDelivery?.date == date {
            delivery.inferredDelivery = nil
        } else {
            return
        }
        preferences?.setCodable(delivery, for: \.announcementDelivery)
    }

    /// A user may have cleared the delivered notification before returning to the app.
    public func reconcileReservation(at date: Date, isPending: Bool, deliveredIDs: [String]) {
        delivery.notifiedIDs.formUnion(deliveredIDs)
        if let reservation = delivery.reservation, !isPending, date >= reservation.date {
            // A late foreground delegate callback can disprove this inference.
            delivery.notifiedIDs.formUnion(delivery.inferredDelivery?.ids ?? [])
            delivery.inferredDelivery = reservation
        }
        delivery.reservation = nil
        preferences?.setCodable(delivery, for: \.announcementDelivery)
    }

    private func updateReadIDs(_ ids: Set<String>) {
        guard ids != readIDs else {
            return
        }
        readIDs = ids
        preferences?.setCodable(ids.isEmpty ? nil : ids, for: \.readAnnouncementIDs)
    }
}
