#if DEBUG
import Foundation
import MHPlatformCore

/// A development host can opt out of all shared storage before any descriptor is resolved.
public enum DevelopmentStorage: Sendable {
    /// Share the development file with extensions and use standard app preferences.
    case shared
    /// Keep the file and preferences local to this development host.
    case isolated

    /// Read the host's immutable build configuration once, including for non-UI entry points.
    public static let current = Self(
        isolated: Bundle.main.object(forInfoDictionaryKey: "IncomesIsolatedDevelopmentStorage") as? Bool == true
    )

    var preferences: MHUserDefaultsSelection {
        switch self {
        case .shared:
            .standard
        case .isolated:
            .suite("Incomes.Development")
        }
    }

    init(isolated: Bool) {
        self = isolated ? .isolated : .shared
    }

    // The isolated host has no permission to resolve the App Group container.
    func databaseURL(sharedDirectory: @autoclosure () -> URL, localDirectory: @autoclosure () -> URL) -> URL {
        let directory = switch self {
        case .shared:
            sharedDirectory()
        case .isolated:
            localDirectory()
        }
        return directory.appendingPathComponent("Incomes-Development.sqlite")
    }
}
#endif
