import SwiftUI

struct ReviewWorkspace: View {
    let ledger: ReviewLedger
    @State private var page = ReviewPage.year
    @State private var firstMonth = "2026-10"
    @State private var secondMonth = "2026-11"
    @State private var payment = "Appleカード"

    var body: some View {
        VStack(alignment: .leading) {
            Text("2026年の振り返り").font(.largeTitle.bold())
            Text("サンプル帳簿　·　基準日 " + ledger.asOf)
                .font(.subheadline).foregroundStyle(.secondary)
            Picker("表示", selection: $page) {
                ForEach(ReviewPage.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.vertical, .zero)
            Form {
                if page == .question {
                    ReviewQuestionForm(ledger: ledger, firstMonth: $firstMonth, secondMonth: $secondMonth)
                } else {
                    ReviewFacts(
                        ledger: ledger,
                        topic: page.topic,
                        firstMonth: $firstMonth,
                        secondMonth: $secondMonth,
                        payment: $payment
                    )
                }
            }
            .formStyle(.grouped)
        }
        .padding()
    }
}
