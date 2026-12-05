import FoundationModels
import SwiftUI

struct ReviewQuestionForm: View {
    let ledger: ReviewLedger
    @Binding var firstMonth: String
    @Binding var secondMonth: String
    @State private var payment = ""

    @State private var question = ""
    @State private var pending: String?
    @State private var suggestion: ReviewTopic?
    @State private var confirmed: ReviewTopic?
    @State private var previous: ReviewTopic?
    @State private var missingPayment = false
    @State private var message = ""

    var body: some View {
        Section("帳簿に質問") {
            TextField("例：今年一番残高が少なかった月を教えて", text: $question)
                .onSubmit(submit)
            HStack {
                Button("端末で質問を読み取る", action: submit)
                    .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || pending != nil)
                if pending != nil { ProgressView().controlSize(.small) }
            }
            if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
        }
        .onChange(of: question) { reset() }
        .task(id: pending) {
            if let pending { await interpret(pending) }
        }
        if let suggestion {
            Section("集計する前に確認") {
                Picker("質問の解釈", selection: Binding(
                    get: { self.suggestion ?? .unsupported },
                    set: { selection in
                        self.suggestion = selection
                        confirmed = nil
                    }
                )) {
                    ForEach(ReviewTopic.allCases, id: \.rawValue) { Text($0.title).tag($0) }
                }
                Text(scope(for: suggestion))
                if suggestion == .namedPayments || suggestion == .clarifyAccount {
                    if missingPayment, suggestion == .namedPayments { Text("質問に一致する明細名を特定できません。対象を選んでください。") }
                    Picker("対象の明細名", selection: $payment) {
                        Text(suggestion == .clarifyAccount ? "支払明細を表示しない" : "選択してください").tag("")
                        ForEach(ledger.paymentNames, id: \.self) { Text($0).tag($0) }
                    }
                    .onChange(of: payment) { confirmed = nil }
                }
                Button("この条件で表示") {
                    confirmed = suggestion
                    previous = suggestion
                }
                .disabled(suggestion == .unsupported || (suggestion == .namedPayments && payment.isEmpty))
            }
        }
        if let confirmed {
            ReviewFacts(
                ledger: ledger,
                topic: confirmed,
                firstMonth: $firstMonth,
                secondMonth: $secondMonth,
                payment: $payment,
                allowsPaymentSelection: false
            )
        }
        ReviewExamples(question: $question)
    }

    private func needsPayment(_ topic: ReviewTopic) -> Bool {
        topic == .namedPayments || topic == .clarifyAccount
    }

    private func scope(for topic: ReviewTopic) -> String {
        switch topic {
        case .compareMonths:
            "対象：\(firstMonth) → \(secondMonth)、全カテゴリ。"
        case .upcomingShortfall:
            "対象：基準日より後の予定明細。"
        case .lowestMonthEnd:
            "対象：この年の完了した月。"
        case .unsupported:
            "質問を書き直すか、上のメニューで集計を選べます。"
        default:
            "対象：2026年の基準日までの登録明細。"
        }
    }

    private func submit() {
        guard pending == nil, !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        reset()
        pending = question
    }

    private func reset() {
        pending = nil
        suggestion = nil
        confirmed = nil
        message = ""
        missingPayment = false
    }

    private func interpret(_ input: String) async {
        defer { if pending == input, !Task.isCancelled { pending = nil } }
        let model = SystemLanguageModel.default
        guard model.isAvailable, model.supportsLocale(Locale(identifier: "ja_JP")) else {
            message = "端末モデルを利用できません。各タブから同じ集計を選べます。"
            return
        }
        let session = LanguageModelSession(model: model, instructions: ReviewQuestion.instructions)
        let prompt = """
        Sample date: \(ledger.asOf). Selected months: \(firstMonth) and \(secondMonth). \
        Previous confirmed view: \(previous?.rawValue ?? "none")
        Question: \(input)
        """
        do {
            let response = try await session.respond(
                to: prompt,
                generating: ReviewQuestion.self,
                options: .init(samplingMode: .greedy)
            )
            guard !Task.isCancelled, pending == input else {
                return
            }
            let result = response.content
            payment = ""
            if needsPayment(result.topic) {
                let matches = ledger.paymentNames.filter { name in
                    let matchesName = name.localizedCaseInsensitiveCompare(result.paymentName) == .orderedSame
                    return input.localizedStandardContains(name) && (result.topic == .clarifyAccount || matchesName)
                }
                missingPayment = matches.count != 1
                payment = missingPayment ? "" : matches[0]
            }
            suggestion = result.topic
        } catch {
            guard !Task.isCancelled, pending == input else {
                return
            }
            message = "解釈できませんでした。もう一度試すか、各タブから集計を選べます。"
        }
    }
}
