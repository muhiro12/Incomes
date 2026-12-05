import FoundationModels

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct ReviewQuestion {
    static let instructions = """
    Interpret one question about a budget planner. Select one view. Do not answer the question.
    yearInReview: overall recap of entries to date in the current year.
    compareMonths: compare outgo for the two selected months, including which category changed.
    lowestAfterEntry: user explicitly asks for the lowest running ledger balance after an entry or during a month.
    lowestMonthEnd: user explicitly asks for the lowest closing month-end balance.
    clarifyBalanceBasis: a lowest balance question without distinguishing month-end from after-entry balance.
    namedPayments: monthly outgo trend for one explicitly named item or merchant. Copy its name.
    clarifyAccount: card assets, outstanding card balance or investment value cannot be inferred from payment entries.
    upcomingShortfall: first future dated entry that takes the planned ledger below zero.
    unsupported: requests about another year, writes, advice, causes beyond the ledger, or unrepresented filters.
    The only comparison period supported is the two selected months. Do not drop a requested constraint.
    A follow-up can refer to the prior confirmed view if supplied. Without context ask for clarification \
    via unsupported.
    """

    var topic: ReviewTopic

    @Guide(description: "Only for namedPayments, copy the exact payment name from the question. Otherwise empty.")
    var paymentName: String
}
