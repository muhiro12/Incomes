enum ReviewPage: String, CaseIterable {
    case year = "年間"
    case compare = "月の比較"
    case item = "明細別"
    case future = "先の予定"
    case question = "質問"

    var topic: ReviewTopic {
        switch self {
        case .year:
            .yearInReview
        case .compare:
            .compareMonths
        case .item:
            .namedPayments
        case .future:
            .upcomingShortfall
        case .question:
            .unsupported
        }
    }
}
