import Foundation
import SwiftData

/// Domain operations for renaming category tags.
public enum TagRenameOperations {
    /// Returns whether `tag` can be renamed as a user-managed category.
    public static func canRenameCategory(_ tag: Tag) -> Bool {
        tag.type == .category
            && CategoryNameSupport.isOthersLike(tag.name) == false
    }

    /// Returns a lightweight preview for renaming a category tag.
    public static func previewCategoryRename(
        context: ModelContext,
        tag: Tag,
        to newName: String,
        ledgerIdentifier: LedgerIdentifier = .default
    ) throws -> TagRenamePreview {
        try validateCategoryRenameSource(tag)

        let affectedItemCount = TagQueryOperations.items(for: tag, ledgerIdentifier: ledgerIdentifier).count
        guard
            let normalizedTargetName = normalizedCategoryRenameTarget(
                newName
            )
        else {
            return .init(
                normalizedTargetName: nil,
                affectedItemCount: affectedItemCount,
                validationError: .invalidTarget,
                isUnchanged: false
            )
        }
        guard normalizedTargetName != tag.name else {
            return .init(
                normalizedTargetName: normalizedTargetName,
                affectedItemCount: affectedItemCount,
                validationError: nil,
                isUnchanged: true
            )
        }
        if let existingTag = try TagQueryOperations.getByName(
            context: context,
            name: normalizedTargetName,
            type: .category,
            ledgerIdentifier: ledgerIdentifier
        ),
        existingTag.id != tag.id,
        !TagQueryOperations.items(for: existingTag, ledgerIdentifier: ledgerIdentifier).isEmpty {
            return .init(
                normalizedTargetName: normalizedTargetName,
                affectedItemCount: affectedItemCount,
                validationError: .duplicateTargetName,
                isUnchanged: false
            )
        }

        return .init(
            normalizedTargetName: normalizedTargetName,
            affectedItemCount: affectedItemCount,
            validationError: nil,
            isUnchanged: false
        )
    }

    /// Prepares an interactive rename or merge and records the displayed membership for save-time review.
    public static func previewReviewedCategoryRename(
        context: ModelContext,
        tag: Tag,
        to newName: String,
        ledgerIdentifier: LedgerIdentifier = .default
    ) throws -> TagRenamePreview {
        try validateCategoryRenameSource(tag)
        let members = TagQueryOperations.items(for: tag, ledgerIdentifier: ledgerIdentifier)
        guard let name = normalizedCategoryRenameTarget(newName), name != tag.name else {
            return try previewCategoryRename(
                context: context, tag: tag, to: newName, ledgerIdentifier: ledgerIdentifier
            )
        }
        let destinations = try context.fetch(.tags(.nameIs(name, type: .category)))
        let localDestinations = destinations.filter { destination in
            !TagQueryOperations.items(for: destination, ledgerIdentifier: ledgerIdentifier).isEmpty
        }
        let destination = localDestinations.first ?? destinations.first
        let destinationItems = destination.map { target in
            TagQueryOperations.items(for: target, ledgerIdentifier: ledgerIdentifier)
        } ?? []
        let sourceIDs = Set(members.map(\.persistentModelID))
        let destinationIDs = Set(destinationItems.map(\.persistentModelID))
        // Ambiguous physical duplicates are not resolved by renaming a single visible category.
        guard localDestinations.count <= 1,
              sourceIDs.isDisjoint(with: destinationIDs),
              members.allSatisfy(isUnambiguousCategoryMember) else {
            return .init(
                normalizedTargetName: name,
                affectedItemCount: members.count,
                validationError: .duplicateTargetName,
                isUnchanged: false
            )
        }
        return .init(
            normalizedTargetName: name,
            affectedItemCount: members.count,
            validationError: nil,
            isUnchanged: false,
            review: .init(
                sourceID: tag.persistentModelID,
                sourceName: tag.name,
                sourceItemIDs: sourceIDs,
                destinationID: destination?.persistentModelID,
                destinationItemIDs: destinationIDs,
                ledgerIdentifier: ledgerIdentifier
            )
        )
    }

    /// Saves the reviewed interactive rename, including a merge only when its membership still matches.
    @discardableResult
    public static func renameReviewedCategoryAndSave(
        context: ModelContext,
        preview: TagRenamePreview,
        ledgerIdentifier: LedgerIdentifier = .default
    ) throws -> Tag {
        try ItemMutationSupport.performAndSave(context: context, pendingChangesError: TagRenameError.pendingChanges) {
            guard preview.canApply, let review = preview.review,
                  review.ledgerIdentifier == ledgerIdentifier,
                  let name = preview.normalizedTargetName,
                  let tag = try TagQueryOperations.getByPersistentID(context: context, persistentID: review.sourceID),
                  tag.name == review.sourceName,
                  try previewReviewedCategoryRename(
                    context: context, tag: tag, to: name, ledgerIdentifier: ledgerIdentifier
                  ) == preview else {
                throw ItemMutationError.targetsChanged
            }
            try LedgerOperations.requireAvailable(ledgerIdentifier, context: context)
            let destination = try review.destinationID.flatMap { identifier in
                try TagQueryOperations.getByPersistentID(context: context, persistentID: identifier)
            }
            guard review.destinationID == nil || destination != nil else {
                throw ItemMutationError.targetsChanged
            }
            return try applyReviewedCategoryRename(
                context: context, tag: tag, destination: destination, name: name, ledgerIdentifier: ledgerIdentifier
            )
        }
    }

    /// Renames within one book and returns the category used by its affected Items.
    @discardableResult
    public static func renameCategory(
        context: ModelContext,
        tag: Tag,
        to newName: String,
        ledgerIdentifier: LedgerIdentifier = .default
    ) throws -> Tag {
        let preview = try previewCategoryRename(
            context: context,
            tag: tag,
            to: newName,
            ledgerIdentifier: ledgerIdentifier
        )
        if let validationError = preview.validationError {
            throw validationError
        }
        guard let normalizedTargetName = preview.normalizedTargetName else {
            throw TagRenameError.invalidTarget
        }
        guard preview.isUnchanged == false else {
            return tag
        }

        let members = TagQueryOperations.items(for: tag)
        let existingTarget = try TagQueryOperations.getByName(
            context: context,
            name: normalizedTargetName,
            type: .category
        )
        if existingTarget == nil, members.allSatisfy({ $0.ledgerIdentifier == ledgerIdentifier }) {
            tag.rename(storedName: normalizedTargetName)
            return tag
        }
        let target = try Tag.create(context: context, name: normalizedTargetName, type: .category)
        for item in TagQueryOperations.items(for: tag, ledgerIdentifier: ledgerIdentifier) {
            item.modify(tags: (item.tags ?? []).filter { $0.id != tag.id } + [target])
        }
        return target
    }

    /// Saves a rename from a clean context before exposing its permanent category identity.
    @discardableResult
    public static func renameCategoryAndSave(
        context: ModelContext,
        tag: Tag,
        to newName: String,
        ledgerIdentifier: LedgerIdentifier = .default
    ) throws -> Tag {
        try MutationPersistenceSupport.withWriteAccess(context: context) {
            guard !context.hasChanges else {
                throw TagRenameError.pendingChanges
            }
            guard context.container.configurations.allSatisfy(\.allowsSave) else {
                throw CocoaError(.fileWriteNoPermission)
            }
            let autosaveEnabled = context.autosaveEnabled
            context.autosaveEnabled = false
            defer {
                context.autosaveEnabled = autosaveEnabled
            }
            do {
                let result = try renameCategory(
                    context: context, tag: tag, to: newName, ledgerIdentifier: ledgerIdentifier
                )
                try context.save()
                return result
            } catch {
                context.rollback()
                throw error
            }
        }
    }
}

private extension TagRenameOperations {
    static func applyReviewedCategoryRename(
        context: ModelContext,
        tag: Tag,
        destination: Tag?,
        name: String,
        ledgerIdentifier: LedgerIdentifier
    ) throws -> Tag {
        let members = TagQueryOperations.items(for: tag)
        if destination == nil, members.allSatisfy({ $0.ledgerIdentifier == ledgerIdentifier }) {
            tag.rename(storedName: name)
            return tag
        }
        let target = try destination ?? Tag.create(context: context, name: name, type: .category)
        for item in members where item.ledgerIdentifier == ledgerIdentifier {
            let retainedTags = (item.tags ?? []).filter { memberTag in
                memberTag.id != tag.id
            }
            item.modify(tags: retainedTags + [target])
        }
        TagMutationOperations.deleteUnused(tags: [tag])
        return target
    }

    static func isUnambiguousCategoryMember(_ item: Item) -> Bool {
        (item.tags ?? []).filter { $0.type == .category }.count == 1
    }

    static func validateCategoryRenameSource(
        _ tag: Tag
    ) throws {
        guard tag.type == .category else {
            throw TagRenameError.unsupportedType
        }
        guard CategoryNameSupport.isOthersLike(tag.name) == false else {
            throw TagRenameError.uncategorizedSource
        }
    }

    static func normalizedCategoryRenameTarget(
        _ rawName: String
    ) -> String? {
        let trimmedName = rawName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !trimmedName.isEmpty else {
            return nil
        }

        let normalizedTargetName = CategoryNameSupport.normalizedStoredName(
            forUserInput: trimmedName
        )
        guard CategoryNameSupport.isOthersLike(normalizedTargetName) == false else {
            return nil
        }

        return normalizedTargetName
    }
}
