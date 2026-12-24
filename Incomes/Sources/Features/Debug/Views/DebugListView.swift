import MHPlatform
import SwiftUI

struct DebugListView: View {
    @Environment(MHLoggingBootstrap.self)
    private var logging

    private let navigateToRoute: (DebugRoute) -> Void

    var body: some View {
        List {
            Section {
                Toggle("Diagnostic Mode", isOn: Binding(
                    get: { logging.isDiagnosticModeEnabled },
                    set: { logging.setDiagnosticModeEnabled($0) }
                ))
                navigationButton("Log Console", route: .diagnostics)
            } footer: {
                Text("Show extra item details and record detailed logs on this device. Review logs before sharing.")
            }
            Section {
                navigationButton("All Items", route: .allItems)
                navigationButton("All Tags", route: .allTags)
            } footer: {
                Text("Inspection does not change your saved items.")
            }
            #if DEBUG
            Section {
                navigationButton("Natural Language Search", route: .naturalLanguageSearch)
            }
            DebugDevelopmentSections()
            #endif
        }
        .navigationTitle("Debug")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .toolbar {
            ToolbarItem {
                CloseButton()
            }
        }
    }

    init(navigateToRoute: @escaping (DebugRoute) -> Void = { _ in
        // No navigation is needed in standalone previews.
    }) {
        self.navigateToRoute = navigateToRoute
    }

    private func navigationButton(_ title: LocalizedStringKey, route: DebugRoute) -> some View {
        Button {
            navigateToRoute(route)
        } label: {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    DebugListView()
}
