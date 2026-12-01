import SwiftUI

struct DataImportCurrencySection: View {
    let fileCode: String?
    let currency: IncomesFileCurrency
    @Binding var choice: IncomesFileCurrency.Choice
    let cancel: () -> Void

    var body: some View {
        Section {
            Picker("Import currency", selection: $choice) {
                Text("Choose an option").tag(IncomesFileCurrency.Choice.undecided)
                Text("Keep the current currency").tag(IncomesFileCurrency.Choice.keepCurrent)
                if let code = currency.adoptionCode(fileCode: fileCode) {
                    Text("Use \(code) for all ledgers").tag(IncomesFileCurrency.Choice.useFile)
                }
            }
            Button("Cancel import", role: .cancel, action: cancel)
        } footer: {
            Text(verbatim: currency.importNotice(fileCode: fileCode))
        }
    }
}
