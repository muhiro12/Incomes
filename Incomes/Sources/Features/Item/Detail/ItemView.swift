import MHDesign
import MHPlatform
import SwiftData
import SwiftUI

struct ItemView {
    @Environment(Item.self)
    private var item
    @Environment(\.isPresented)
    private var isPresented

    @Environment(MHLoggingBootstrap.self)
    private var logging
    @Environment(\.mhDesignMetrics)
    private var designMetrics
}

extension ItemView: View {
    var body: some View {
        IncomesSheetForm {
            ItemSection()
            if logging.isDiagnosticModeEnabled {
                DebugSection()
            }
            Section {
                EditItemButton()
                DuplicateItemButton()
                ShareItemContentButton()
                DeleteItemButton()
            }
        }
        .contentMargins(.bottom, designMetrics.spacing.inline, for: .scrollContent)
        .navigationTitle(item.content)
        .itemEntityIdentifier(item)
        .toolbar {
            if isPresented {
                ToolbarItem {
                    CloseButton()
                }
            }
        }
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    @Previewable @Query var items: [Item]

    NavigationStack {
        ItemView()
            .environment(items[0])
    }
}
