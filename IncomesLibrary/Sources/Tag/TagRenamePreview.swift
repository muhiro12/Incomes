import Foundation
import SwiftData

/// Lightweight preview data for a tag rename before applying changes.
public struct TagRenamePreview: Equatable {
    /// Immutable identity and membership presented by the interactive preview.
    struct Review: Equatable {
        let sourceID: PersistentIdentifier
        let sourceName: String
        let sourceItemIDs: Set<PersistentIdentifier>
        let destinationID: PersistentIdentifier?
        let destinationItemIDs: Set<PersistentIdentifier>
        let ledgerIdentifier: LedgerIdentifier
    }

    /// Normalized stored name that would be applied on success.
    public let normalizedTargetName: String?
    /// Number of items affected by the rename.
    public let affectedItemCount: Int
    /// Number of items already in the destination group in the selected ledger.
    public var destinationItemCount: Int {
        review?.destinationItemIDs.count ?? 0
    }

    /// True when applying this reviewed change will combine existing categories.
    public var isMerge: Bool {
        canApply && destinationItemCount > 0
    }

    /// Validation error for the proposed target name, if any.
    public let validationError: TagRenameError?
    /// True when the normalized target matches the current stored name.
    public let isUnchanged: Bool

    /// True when the rename can be applied immediately.
    public var canApply: Bool {
        normalizedTargetName != nil
            && validationError == nil
            && isUnchanged == false
    }

    let review: Review?

    /// Creates a preview value for a pending tag rename.
    public init(
        normalizedTargetName: String?,
        affectedItemCount: Int,
        validationError: TagRenameError?,
        isUnchanged: Bool
    ) {
        self.init(
            normalizedTargetName: normalizedTargetName,
            affectedItemCount: affectedItemCount,
            validationError: validationError,
            isUnchanged: isUnchanged,
            review: nil
        )
    }

    init(
        normalizedTargetName: String?,
        affectedItemCount: Int,
        validationError: TagRenameError?,
        isUnchanged: Bool,
        review: Review?
    ) {
        self.normalizedTargetName = normalizedTargetName
        self.affectedItemCount = affectedItemCount
        self.validationError = validationError
        self.isUnchanged = isUnchanged
        self.review = review
    }
}
