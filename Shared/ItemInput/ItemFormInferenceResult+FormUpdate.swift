import IncomesLibrary

@available(iOS 26.0, macOS 26.0, *)
extension ItemFormInferenceResult {
    /// The host and sharing adapters review the same inferred field values.
    var formUpdate: ItemFormInferenceUpdate {
        .init(
            dateString: date,
            content: content,
            income: hasUnspecifiedAmount ? nil : income,
            outgo: hasUnspecifiedAmount ? nil : outgo,
            category: category
        )
    }
}
