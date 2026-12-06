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

    private static let maximumAge: TimeInterval = 86_400

    /// Supplies localized announcements within the current visibility and freshness windows.
    public let store = makeStore()

    private let preferences: MHPreferenceStore?
    private var readIDs: Set<String>
    @ObservationIgnored private var publishedIDs = Set<String>()

    /// Omit preferences for an isolated, in-memory preview.
    public init(preferences: MHPreferenceStore? = nil) {
        self.preferences = preferences
        readIDs = preferences?.codable(for: \.readAnnouncementIDs) ?? []
    }

    /// Creates a fresh in-memory store for the app or an isolated preview.
    public static func makeStore() -> MHAnnouncementStore {
        .init(maximumAge: maximumAge)
    }

    /// Reconciles device-local read history with a validated publication.
    public func receive(_ response: MHRemoteConfigResponse<MHRemoteConfigSection<MHAnnouncementFeed>>) {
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

    private func updateReadIDs(_ ids: Set<String>) {
        guard ids != readIDs else {
            return
        }
        readIDs = ids
        preferences?.setCodable(ids.isEmpty ? nil : ids, for: \.readAnnouncementIDs)
    }
}
