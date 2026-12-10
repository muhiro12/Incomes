import Foundation

/// Device-local history for one pending unread reminder.
public struct AnnouncementDeliveryState: Codable, Sendable {
    struct Reservation: Codable, Sendable {
        let ids: [String]
        let date: Date
    }

    var notifiedIDs = Set<String>()
    var reservation: Reservation?
    var inferredDelivery: Reservation?
}
