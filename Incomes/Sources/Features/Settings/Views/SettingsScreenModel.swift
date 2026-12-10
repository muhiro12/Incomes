import SwiftData

@MainActor
@Observable
final class SettingsScreenModel {
    enum DestructiveAction: Equatable {
        case deleteAll
        case deleteDebugData
    }

    var destructiveAction: DestructiveAction?

    private(set) var hasDuplicateTags = false
    private(set) var hasOrphanTags = false
    private(set) var hasDebugData = false

    func loadStatus(
        context: ModelContext
    ) {
        do {
            let status = try SettingsActionCoordinator.loadStatus(context: context)
            hasDuplicateTags = status.hasDuplicateTags
            hasOrphanTags = status.hasOrphanTags
            hasDebugData = status.hasDebugData
        } catch {
            assertionFailure(error.localizedDescription)
            hasDuplicateTags = false
            hasOrphanTags = false
            hasDebugData = false
        }
    }

    func presentDestructiveAction(
        _ action: DestructiveAction
    ) {
        destructiveAction = action
    }

    func dismissDestructiveAction() {
        destructiveAction = nil
    }

    func isPresenting(
        _ action: DestructiveAction
    ) -> Bool {
        destructiveAction == action
    }
}
