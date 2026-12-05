import FoundationModels

@available(iOS 26.0, macOS 26.0, *)
@Generable
enum ReviewTopic: String, CaseIterable {
    case yearInReview
    case compareMonths
    case lowestAfterEntry
    case lowestMonthEnd
    case clarifyBalanceBasis
    case namedPayments
    case clarifyAccount
    case upcomingShortfall
    case unsupported
}

extension ReviewTopic {
    var title: String {
        switch self {
        case .yearInReview:
            "年間の登録収支"
        case .compareMonths:
            "選んだ2か月の支出比較"
        case .lowestAfterEntry:
            "明細直後の最低残高"
        case .lowestMonthEnd:
            "完了した月の月末最低残高"
        case .clarifyBalanceBasis:
            "月中と月末、両方の最低残高"
        case .namedPayments:
            "明細名ごとの支払額"
        case .clarifyAccount:
            "カード残高と支払明細の違い"
        case .upcomingShortfall:
            "予定で初めてマイナスになる日"
        case .unsupported:
            "集計を特定できない"
        }
    }
}
