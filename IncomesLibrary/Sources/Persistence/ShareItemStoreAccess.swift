#if os(iOS)
import Darwin
import Foundation
import SwiftData

/// A local writer for an existing, app-prepared store. The app alone performs
/// migration and owns CloudKit mirroring.
public struct ShareItemStoreAccess {
    // A synchronous lock scope must never escape into another Swift task. The
    // current thread owns the descriptor until the closure returns; a matching
    // context can reuse that ownership, while independent acquisitions refuse.
    private enum WriteOwner {
        case independent
        case appPreparation
        case context(ObjectIdentifier)
    }

    private struct WriteScope {
        let access: ShareItemStoreAccess
        let owner: WriteOwner
    }

    public enum Failure: LocalizedError, CustomLocalizedStringResourceConvertible {
        case unavailable, notPrepared, busy

        public var errorDescription: String? {
            String(localized: localizedStringResource)
        }

        /// Recovery guidance can be presented by the host and Share Extension.
        public var localizedStringResource: LocalizedStringResource {
            switch self {
            case .unavailable:
                .init("Incomes’ shared store is unavailable.", bundle: .atURL(Bundle.module.bundleURL))
            case .notPrepared:
                .init(
                    "Open Incomes first to prepare its books, then try again.",
                    bundle: .atURL(Bundle.module.bundleURL)
                )
            case .busy:
                .init("Another Incomes operation is in progress. Try again.", bundle: .atURL(Bundle.module.bundleURL))
            }
        }
    }

    /// The containing app owns these effective, device-local editing decisions.
    /// No StoreKit credential or private preferences domain is copied.
    public struct EditingPolicy: Codable, Equatable, Sendable {
        public let isPremium: Bool
        public let allowsUnverifiedEditing: Bool

        public init(isPremium: Bool, allowsUnverifiedEditing: Bool) {
            self.isPremium = isPremium
            self.allowsUnverifiedEditing = allowsUnverifiedEditing
        }
    }

    /// Captured policy and installation evidence. The generation is checked
    /// again while holding the shared writer lock.
    public struct Authorization: Sendable {
        public let generation: UUID
        public let policyDigest: Data?
        public let editingPolicy: EditingPolicy
    }

    struct Readiness: Codable, Equatable {
        let installation: String
        let schema: String
        let fileNumber: UInt64
        let authorization: UUID
        let policyDigest: Data?
        let editingPolicy: EditingPolicy
    }

    private static let scopeKey = "com.muhiro12.Incomes.ShareItemStoreAccess.WriteScope"

    private static var currentScope: WriteScope? {
        Thread.current.threadDictionary[scopeKey] as? WriteScope
    }

    let storeURL: URL
    let coordinationURL: URL

    var readinessURL: URL {
        coordinationURL.appendingPathComponent("readiness.json")
    }

    private var currentSchema: String {
        String(describing: IncomesSchemaV2.versionIdentifier)
    }

    /// Resolves the verified App Group location for the live store.
    public static func production() throws -> Self {
        guard let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroup.id
        ) else {
            throw Failure.unavailable
        }
        let store = Database.storeURL(in: group)
        guard store.standardizedFileURL.path.hasPrefix(group.standardizedFileURL.path + "/") else {
            throw Failure.unavailable
        }
        return .init(
            storeURL: store,
            coordinationURL: group.appendingPathComponent("IncomesShareAccess", isDirectory: true)
        )
    }

    /// The same app build and schema must have completed startup before sharing.
    public static func installationIdentity(bundle: Bundle) throws -> String {
        guard let identifier = bundle.bundleIdentifier,
              let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String else {
            throw Failure.unavailable
        }
        return "\(identifier)|\(version)|\(build)"
    }

    static func isMissing(_ error: any Error) -> Bool {
        let failure = error as NSError
        guard failure.domain == NSCocoaErrorDomain else {
            return false
        }
        return failure.code == CocoaError.fileNoSuchFile.rawValue
            || failure.code == CocoaError.fileReadNoSuchFile.rawValue
    }

    /// Acquires a nonblocking process lock. Never suspend an asynchronous
    /// operation while owning it, since an extension may be terminated.
    public func withExclusiveAccess<Value>(_ operation: () throws -> Value) throws -> Value {
        try FileManager.default.createDirectory(at: coordinationURL, withIntermediateDirectories: true)
        let lockURL = coordinationURL.appendingPathComponent("writer.lock")
        let descriptor = open(lockURL.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            throw Failure.unavailable
        }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            throw Failure.busy
        }
        defer { flock(descriptor, LOCK_UN) }
        return try withScope(owner: .independent, operation)
    }

    /// App-only store setup: invalidate the old marker before any migration.
    public func prepareAppStore<Value>(_ operation: () throws -> Value) throws -> Value {
        try withExclusiveAccess {
            try removeReadiness()
            return try withScope(owner: .appPreparation, operation)
        }
    }

    /// Pause extension writes before the app can accept newer evidence.
    public func invalidateReadiness() throws {
        try withExclusiveAccess {
            try removeReadiness()
        }
    }

    private func removeReadiness() throws {
        do {
            try FileManager.default.removeItem(at: readinessURL)
        } catch {
            guard Self.isMissing(error) else {
                throw error
            }
        }
    }

    /// App-only readiness is published after the store and shared update
    /// evidence controller are both installed successfully.
    public func markReady(
        installation: String,
        container: ModelContainer,
        policyDigest: Data?,
        editingPolicy: EditingPolicy
    ) throws {
        try withExclusiveAccess {
            try publishReadiness(
                installation: installation,
                container: container,
                policyDigest: policyDigest,
                editingPolicy: editingPolicy
            )
        }
    }

    /// Atomically invalidates old authorization, mirrors owner evidence, then
    /// publishes a new generation. A failed mirror leaves sharing unavailable.
    public func publishOwnerAuthorization(
        installation: String,
        container: ModelContainer,
        storage: SharedRemoteUpdateStorage,
        editingPolicy: EditingPolicy
    ) throws {
        try withExclusiveAccess {
            try removeReadiness()
            let digest = try storage.refreshMirror()
            try publishReadiness(
                installation: installation, container: container, policyDigest: digest, editingPolicy: editingPolicy
            )
        }
    }

    /// Captures the readiness generation before the asynchronous policy check.
    public func extensionAuthorization(installation: String) throws -> Authorization {
        try withExclusiveAccess {
            let recorded = try readiness(installation: installation)
            return .init(
                generation: recorded.authorization,
                policyDigest: recorded.policyDigest,
                editingPolicy: recorded.editingPolicy
            )
        }
    }

    /// Returns current book metadata as values from a local read-only context.
    /// The caller must keep the destination explicit rather than infer a book.
    @preconcurrency
    @MainActor
    public func extensionLedgers(installation: String, authorization: UUID) throws -> [LedgerRecord] {
        try withExclusiveAccess {
            guard try readiness(installation: installation).authorization == authorization else {
                throw Failure.notPrepared
            }
            let container = try ModelContainerFactory.readOnly(at: storeURL)
            return try LedgerOperations.ledgers(context: ModelContext(container))
        }
    }

    /// Opens a current, initialized store without a migration plan or CloudKit.
    /// A policy refresh or store reinitialization invalidates an older check.
    /// Keeps the fresh context and synchronous save inside the same lock.
    @preconcurrency
    @MainActor
    public func withExtensionWriter<Value>(
        installation: String,
        authorization: UUID,
        _ operation: (ModelContext) throws -> Value
    ) throws -> Value {
        try withExclusiveAccess {
            guard try readiness(installation: installation).authorization == authorization else {
                throw Failure.notPrepared
            }
            // Refuse a store that the current read-only schema cannot open.
            _ = try ModelContainerFactory.readOnly(at: storeURL)
            let container = try ModelContainer(
                for: Schema(versionedSchema: IncomesSchemaV2.self),
                configurations: [.init(url: storeURL, allowsSave: true, cloudKitDatabase: .none)]
            )
            let context = ModelContext(container)
            context.autosaveEnabled = false
            return try withScope(owner: .context(ObjectIdentifier(context))) {
                try operation(context)
            }
        }
    }

    private func readiness(installation: String) throws -> Readiness {
        guard let data = try? Data(contentsOf: readinessURL),
              let recorded = try? JSONDecoder().decode(Readiness.self, from: data),
              recorded.installation == installation,
              recorded.schema == currentSchema,
              recorded.fileNumber == (try currentFileNumber()) else {
            throw Failure.notPrepared
        }
        return recorded
    }

    private func currentFileNumber() throws -> UInt64 {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: storeURL.path),
              let fileNumber = attributes[.systemFileNumber] as? UInt64 else {
            throw Failure.notPrepared
        }
        return fileNumber
    }
}

extension ShareItemStoreAccess {
    /// Serializes canonical app mutations with the separate extension process.
    /// Unrelated development and preview stores keep their existing path.
    public static func withAppWriteAccess<Value>(
        context: ModelContext?,
        _ operation: () throws -> Value
    ) throws -> Value {
        guard let context else {
            return try operation()
        }
        if let scope = currentScope, scope.access.contains(context) {
            return try scope.access.withAppWriteAccess(context: context, operation)
        }
        guard let access = try? production(), access.contains(context) else {
            // No extension can open an unverified group location. Watch,
            // previews and test fixtures keep their original write path.
            return try operation()
        }
        return try access.withAppWriteAccess(context: context, operation)
    }

    func withAppWriteAccess<Value>(context: ModelContext, _ operation: () throws -> Value) throws -> Value {
        guard contains(context) else {
            return try operation()
        }
        if let scope = Self.currentScope, scope.access.coordinationURL == coordinationURL {
            switch scope.owner {
            case .appPreparation:
                return try operation()
            case .context(let identifier) where identifier == ObjectIdentifier(context):
                return try operation()
            default:
                break
            }
        }
        // An independent attempt cannot inherit another context's write access.
        return try withExclusiveAccess {
            try withScope(owner: .context(ObjectIdentifier(context)), operation)
        }
    }

    private func contains(_ context: ModelContext) -> Bool {
        context.container.configurations.contains { configuration in
            configuration.url.standardizedFileURL == storeURL.standardizedFileURL
        }
    }

    private func withScope<Value>(owner: WriteOwner, _ operation: () throws -> Value) throws -> Value {
        let dictionary = Thread.current.threadDictionary
        let previous = dictionary[Self.scopeKey]
        dictionary[Self.scopeKey] = WriteScope(access: self, owner: owner)
        defer {
            if let previous {
                dictionary[Self.scopeKey] = previous
            } else {
                dictionary.removeObject(forKey: Self.scopeKey)
            }
        }
        return try operation()
    }
    private func publishReadiness(
        installation: String,
        container: ModelContainer,
        policyDigest: Data?,
        editingPolicy: EditingPolicy
    ) throws {
        guard container.configurations.count == 1,
              container.configurations.first?.url.standardizedFileURL == storeURL.standardizedFileURL,
              container.configurations.first?.allowsSave == true else {
            throw Failure.unavailable
        }
        let readiness = Readiness(
            installation: installation,
            schema: currentSchema,
            fileNumber: try currentFileNumber(),
            authorization: .init(),
            policyDigest: policyDigest,
            editingPolicy: editingPolicy
        )
        try JSONEncoder().encode(readiness).write(to: readinessURL, options: .atomic)
    }
}
#endif
