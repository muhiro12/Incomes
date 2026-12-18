#if os(macOS)
import SwiftData
import SwiftUI

struct IncomesMCPResultView: View {
    let display: IncomesLocalMCPAccess.Display
    let models: [Item]

    @Environment(\.modelContext)
    private var context

    var body: some View {
        List {
            content
        }
    }

    @ViewBuilder private var content: some View {
        if let first = models.first {
            let identifier = first.ledgerIdentifier
            Group {
                switch display {
                case .item:
                    IntentItemSection()
                        .environment(first)
                case .list:
                    IntentItemListSection(models)
                case .charts:
                    IntentChartSectionGroup(.items(.idsAre(models.map(\.id)), ledgerIdentifier: identifier))
                }
            }
            .environment(\.ledgerIdentifier, identifier)
            .environment(
                \.ledgerBalances,
                (try? LedgerBalanceOperations.snapshot(context: context, ledgerIdentifier: identifier))?.balances ?? [:]
            )
        } else {
            Text(LocalizedStringResource("Not Found", table: "AppIntents"))
        }
    }
}
#endif
