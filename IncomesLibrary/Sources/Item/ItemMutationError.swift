import Foundation

/// Failures that prevent an edit or deletion from owning its save boundary.
public enum ItemMutationError: LocalizedError, Equatable, Sendable {
    /// The calling context contains changes owned by another operation.
    case pendingChanges

    /// The items displayed before saving no longer match the selected records.
    case targetsChanged

    public var errorDescription: String? {
        switch self {
        case .targetsChanged:
            String(localized: "The affected items changed. Review them again before saving.", bundle: .module)
        case .pendingChanges:
            String(
                localized: "Your other changes are still unsaved. Finish saving them before changing entries.",
                bundle: .module
            )
        }
    }
}
