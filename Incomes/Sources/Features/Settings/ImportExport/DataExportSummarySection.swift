import SwiftUI

struct DataExportSummarySection: View {
    let overview: ItemExportOverview

    var body: some View {
        Section {
            LabeledContent("Items") {
                Text(overview.totalCount, format: .number)
            }
            if let firstDate = overview.firstDate,
               let lastDate = overview.lastDate {
                LabeledContent("Period") {
                    Text((firstDate..<lastDate).formatted(.interval.year().month().day()))
                }
            }
        } header: {
            Text("Contents")
        } footer: {
            Text(
                """
                Use your financial records in other apps or transfer them to another device. \
                Only share the file with people and apps you trust.
                """
            )
        }
    }
}
