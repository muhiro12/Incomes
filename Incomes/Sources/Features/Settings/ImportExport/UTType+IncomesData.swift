import UniformTypeIdentifiers

extension UTType {
    #if DEBUG
    nonisolated static let incomesData = UTType(
        importedAs: ItemExportOperations.fileTypeIdentifier,
        conformingTo: .json
    )
    #else
    nonisolated static let incomesData = UTType(
        exportedAs: ItemExportOperations.fileTypeIdentifier,
        conformingTo: .json
    )
    #endif
}
