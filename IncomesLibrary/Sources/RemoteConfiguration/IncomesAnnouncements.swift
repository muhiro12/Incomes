import Foundation
import MHPlatformCore

/// Incomes displays notices for one day after their original fetch.
public enum IncomesAnnouncements {
    private static let maximumAge: TimeInterval = 86_400

    /// Creates a fresh in-memory store for the app or an isolated preview.
    @preconcurrency
    @MainActor
    public static func makeStore() -> MHAnnouncementStore {
        .init(maximumAge: maximumAge)
    }
}
