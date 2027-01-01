import SwiftData

/// Commits an operation after its caller has established clean-context ownership.
enum MutationPersistenceSupport {
    static func withWriteAccess<Value>(context: ModelContext, operation: () throws -> Value) throws -> Value {
        #if os(iOS)
        try ShareItemStoreAccess.withAppWriteAccess(context: context, operation)
        #else
        try operation()
        #endif
    }

    static func commit<Value>(context: ModelContext, operation: () throws -> Value) throws -> Value {
        try withWriteAccess(context: context) {
            try commitOwnedChanges(context: context, operation: operation)
        }
    }

    private static func commitOwnedChanges<Value>(
        context: ModelContext,
        operation: () throws -> Value
    ) throws -> Value {
        let autosaveEnabled = context.autosaveEnabled
        context.autosaveEnabled = false
        defer {
            context.autosaveEnabled = autosaveEnabled
        }
        do {
            let value = try operation()
            try context.save()
            return value
        } catch {
            context.rollback()
            throw error
        }
    }
}
