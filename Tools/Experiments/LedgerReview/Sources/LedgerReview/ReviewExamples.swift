import SwiftUI

struct ReviewExamples: View {
    private struct Example: Decodable {
        let question: String
        let onDevice: String
        let cloud: String
    }

    @Binding var question: String
    @State private var selection = 0
    @State private var examples = [Example]()

    var body: some View {
        Section {
            if examples.indices.contains(selection) {
                let example = examples[selection]
                Picker("質問例", selection: $selection) {
                    ForEach(examples.indices, id: \.self) { index in
                        Text(examples[index].question).tag(index)
                    }
                }
                LabeledContent("オンデバイス", value: ReviewTopic(rawValue: example.onDevice)?.title ?? "—")
                LabeledContent("PCC", value: ReviewTopic(rawValue: example.cloud)?.title ?? "—")
                Button("この質問例を入力") { question = example.question }
            }
        } header: {
            Text("同じ質問をどう解釈したか")
        } footer: {
            Text("iOS 27.2 Simulatorで測定した提案です。「端末で質問を読み取る」では新しく推論します。")
        }
        .task {
            if let url = Bundle.main.url(forResource: "comparisons", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let saved = try? JSONDecoder().decode([Example].self, from: data) {
                examples = saved
            }
        }
    }
}
