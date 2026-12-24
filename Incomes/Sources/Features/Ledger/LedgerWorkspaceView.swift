import MHPlatform
import SwiftData
import SwiftUI

/// Each window keeps its own book selection; switching never rewrites ownership.
struct LedgerWorkspaceView: View {
    private typealias LedgerLists = (inventory: [LedgerRecord], menu: [LedgerRecord])

    @Environment(IncomesRouteInbox.self)
    private var routeInbox

    @Environment(\.modelContext)
    private var context
    @Query(.tags(.ledgerMetadata))
    private var metadata: [Tag]
    @Query(.allLedgerItems())
    private var items: [Item]

    #if os(macOS) && DEBUG
    @State private var selectedIdentifier = "default"
    #else
    @SceneStorage("LedgerWorkspace.selectedIdentifier")
    private var selectedIdentifier = "default"
    #endif

    @State private var isManagementPresented = false
    @State private var showsManagementNotificationSettings = false
    @State private var showsUnassignedNotificationSettings = false
    @State private var router: MainNavigationRouter = .init()

    var body: some View {
        let identifier = LedgerIdentifier(rawValue: selectedIdentifier)
        let result = loadLedgers()
        VStack(spacing: .zero) {
            if items.contains(where: { $0.ledgerIdentifier == .unassigned }), identifier != .unassigned {
                Button {
                    selectedIdentifier = LedgerIdentifier.unassigned.rawValue
                } label: {
                    Label("Review Unassigned Items", systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
            }
            if router.ledgerIdentifier == identifier {
                bookContent(identifier: identifier, result: result)
            } else {
                ProgressView()
            }
        }
        .task(id: selectedIdentifier) {
            guard !Task.isCancelled else {
                return
            }
            let selected = LedgerIdentifier(rawValue: selectedIdentifier)
            if router.ledgerIdentifier != selected {
                router = .init(ledgerIdentifier: selected)
            }
        }
        .mhRouteHandler(routeInbox) { route in
            let selected = LedgerIdentifier(rawValue: selectedIdentifier)
            if route == .settingsNotifications {
                if isManagementPresented {
                    showsManagementNotificationSettings = true
                    return
                }
                if selected == .unassigned {
                    showsUnassignedNotificationSettings = true
                    return
                }
            }
            let owner = MainNavigationOperations.ledgerIdentifier(
                forExternalRoute: route,
                context: context,
                currentLedgerIdentifier: selected
            )
            if router.ledgerIdentifier != owner {
                router = .init(ledgerIdentifier: owner)
            }
            selectedIdentifier = owner.rawValue
            try router.handleIncomingRoute(route, context: context)
        }
    }

    @ViewBuilder
    private func bookContent(identifier: LedgerIdentifier, result: Result<LedgerLists, Error>) -> some View {
        switch result {
        case .success(let lists):
            let ledgers = lists.menu
            let menu = LedgerSelectionMenu(
                ledgers: ledgers,
                selectedIdentifier: $selectedIdentifier,
                manage: presentManagement
            )
            Group {
                if identifier == .unassigned {
                    UnassignedItemsView(ledgers: ledgers, ledgerMenu: menu)
                        .notificationSettingsSheet(isPresented: $showsUnassignedNotificationSettings)
                } else {
                    LedgerContentView(
                        ledgerIdentifier: identifier,
                        issue: ledgers.first { $0.id == identifier }?.issue,
                        ownershipIssue: LedgerOperations.ownershipIssue(in: items),
                        ledgerMenu: menu,
                        router: router
                    )
                }
            }
            .id(identifier)
            .environment(\.selectedLedgerIdentifier, $selectedIdentifier)
            .sheet(isPresented: $isManagementPresented) {
                NavigationStack {
                    LedgerManagementView(selectedIdentifier: $selectedIdentifier)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done", systemImage: "checkmark") {
                                    isManagementPresented = false
                                }
                            }
                        }
                }
                #if os(macOS)
                .incomesSheetPresentation()
                #endif
                .notificationSettingsSheet(isPresented: $showsManagementNotificationSettings)
            }
            .environment(\.workspaceLedgers, lists.inventory)

        case .failure(let error):
            ContentUnavailableView(
                "Ledgers Unavailable",
                systemImage: "exclamationmark.triangle",
                description: Text(error.localizedDescription)
            )
        }
    }

    private func presentManagement() {
        isManagementPresented = true
    }

    private func loadLedgers() -> Result<LedgerLists, Error> {
        // Live queries invalidate this inventory when synced records or metadata change.
        _ = metadata.map(\.name)
        _ = items.map(\.ledgerIdentifier)
        return Result {
            let inventory = try LedgerOperations.ledgers(context: context)
            // Only the switcher needs a placeholder for a missing selection.
            var ledgers = inventory
            let selected = LedgerIdentifier(rawValue: selectedIdentifier)
            if !ledgers.contains(where: { $0.id == selected }) {
                ledgers.append(try LedgerOperations.ledger(selected, context: context))
            }
            return (inventory, ledgers)
        }
    }
}
