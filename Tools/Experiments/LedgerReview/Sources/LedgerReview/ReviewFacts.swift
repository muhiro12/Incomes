import SwiftUI

struct ReviewFacts: View {
    let ledger: ReviewLedger
    let topic: ReviewTopic
    @Binding var firstMonth: String
    @Binding var secondMonth: String
    @Binding var payment: String
    var allowsPaymentSelection = true

    var body: some View {
        switch topic {
        case .yearInReview:
            Section("基準日までの登録明細") {
                LabeledContent("収入", value: yen(ledger.toDate.reduce(0) { $0 + max(0, $1.entry.amount) }))
                LabeledContent("支出", value: yen(ledger.toDate.reduce(0) { $0 - min(0, $1.entry.amount) }))
            }
            minimums
        case .lowestAfterEntry, .lowestMonthEnd, .clarifyBalanceBasis:
            minimums
        case .compareMonths:
            comparison
        case .namedPayments:
            paymentTrend
        case .upcomingShortfall:
            Section("基準日より後の予定") {
                if let row = ledger.firstShortfall {
                    LabeledContent("初めてマイナスになる日", value: row.entry.day)
                    LabeledContent(row.entry.name, value: yen(row.entry.amount))
                    LabeledContent("この明細の直前", value: yen(row.balance - row.entry.amount))
                    LabeledContent("この明細の直後", value: yen(row.balance))
                } else { Text("予定に、残高がプラスまたはゼロからマイナスに変わる明細はありません。") }
            }
        case .clarifyAccount:
            Section("カードの資産・利用残高") {
                Text("この帳簿にあるのは支払いの明細です。カード会社が管理する残高は確認できません。")
            }
            if !payment.isEmpty { paymentTrend }
        case .unsupported:
            Text("この条件に対応する集計はありません。対象を選び直せます。")
        }
    }

    @ViewBuilder private var minimums: some View {
        if topic != .lowestMonthEnd {
            minimumSection("明細直後の最低残高", rows: ledger.toDate, showsClosingDateNote: false)
        }
        if topic != .lowestAfterEntry {
            minimumSection("完了した月の月末最低残高", rows: ledger.monthEnds, showsClosingDateNote: true)
        }
    }

    private var comparison: some View {
        let first = ledger.categoryAmounts(month: firstMonth)
        let second = ledger.categoryAmounts(month: secondMonth)
        let categories = Set(first.keys).union(second.keys).sorted { left, right in
            let lhs = abs(second[left, default: 0] - first[left, default: 0])
            let rhs = abs(second[right, default: 0] - first[right, default: 0])
            return lhs == rhs ? left < right : lhs > rhs
        }
        return Section("選んだ月の登録支出・予定を含む") {
            monthPicker("比較元", selection: $firstMonth)
            monthPicker("比較先", selection: $secondMonth)
            let before = first.values.reduce(0, +)
            let after = second.values.reduce(0, +)
            LabeledContent("支出合計", value: yen(before) + " → " + yen(after))
            LabeledContent("支出の差", value: yen(after - before))
            ForEach(categories, id: \.self) { category in
                DisclosureGroup(category + "　" + yen(second[category, default: 0] - first[category, default: 0])) {
                    ForEach([firstMonth, secondMonth].uniquedMonths, id: \.self) { month in
                        ForEach(ledger.expenses(month: month).filter { $0.category == category }) { row in
                            LabeledContent(row.day + "  " + row.name, value: yen(-row.amount))
                        }
                    }
                }
            }
        }
    }

    private var paymentTrend: some View {
        Section("基準日までの月別支払額") {
            if allowsPaymentSelection {
                Picker("明細名", selection: $payment) {
                    ForEach(ledger.paymentNames, id: \.self) { Text($0).tag($0) }
                }
            } else {
                LabeledContent("明細名", value: payment)
            }
            let cutoffMonth = String(ledger.asOf.prefix(ReviewLedger.yearMonthLength))
            ForEach(ledger.months.filter { $0 <= cutoffMonth }, id: \.self) { month in
                let rows = ledger.expenses(month: month, name: payment).filter { $0.day <= ledger.asOf }
                DisclosureGroup(month + "　" + yen(-rows.reduce(0) { $0 + $1.amount })) {
                    if rows.isEmpty { Text("基準日までの該当明細なし") }
                    ForEach(rows) { row in LabeledContent(row.day + "  " + row.name, value: yen(-row.amount)) }
                }
            }
        }
    }

    private func minimumSection(_ title: String, rows: [ReviewSnapshot], showsClosingDateNote: Bool) -> some View {
        Section {
            if let minimum = rows.map(\.balance).min() {
                LabeledContent(title, value: yen(minimum))
                ForEach(rows.filter { $0.balance == minimum }) { row in
                    DisclosureGroup(row.entry.day + "　" + row.entry.name) {
                        LabeledContent("明細の増減額", value: yen(row.entry.amount))
                        LabeledContent("直前の帳簿残高", value: yen(row.balance - row.entry.amount))
                        LabeledContent("直後の帳簿残高", value: yen(row.balance))
                    }
                }
            } else { Text("対象の明細はありません。") }
        } footer: {
            if showsClosingDateNote {
                Text("根拠はその月の最終明細です。表示する日付は明細の登録日です。")
            }
        }
    }

    private func monthPicker(_ title: String, selection: Binding<String>) -> some View {
        Picker(title, selection: selection) {
            ForEach(ledger.months, id: \.self) { Text($0).tag($0) }
        }
    }
}

private extension Array where Element == String {
    var uniquedMonths: [String] { Array(Set(self)).sorted() }
}
