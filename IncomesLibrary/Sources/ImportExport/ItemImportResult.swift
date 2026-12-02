/// Record counts an import adds, removes, and leaves unchanged.
public struct ItemImportResult: Equatable, Sendable {
    /// Items inserted from the file.
    public let addedCount: Int
    /// Store items removed.
    public let removedCount: Int
    /// Items equal on both sides and left in place.
    public let unchangedCount: Int
    /// Ledger names created or explicitly replaced from the reviewed file.
    public let changedLedgerCount: Int

    /// Whether applying this plan changes any ledger metadata or items.
    public var hasChanges: Bool {
        addedCount > .zero || removedCount > .zero || changedLedgerCount > .zero
    }

    public init(addedCount: Int, removedCount: Int, unchangedCount: Int, changedLedgerCount: Int = 0) {
        self.addedCount = addedCount
        self.removedCount = removedCount
        self.unchangedCount = unchangedCount
        self.changedLedgerCount = changedLedgerCount
    }
}
