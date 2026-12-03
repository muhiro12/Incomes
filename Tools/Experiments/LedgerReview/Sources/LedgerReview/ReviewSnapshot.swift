struct ReviewSnapshot: Identifiable {
    let entry: ReviewEntry
    let balance: Int

    var id: String { entry.id }
}
