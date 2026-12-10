//
//  SettingsNavigationView.swift
//  Incomes Playgrounds
//
//  Created by Hiromu Nakano on 9/20/24.
//

import SwiftUI

struct SettingsNavigationView: View {
    @Binding private var incomingDestination: SettingsNavigationDestination?

    @State private var path: [SettingsNavigationDestination] = []
    @State private var isSubscriptionPresented = false

    private let navigateToRoute: (IncomesRoute) -> Void

    var body: some View {
        NavigationStack(path: $path) {
            SettingsListView(
                navigateToRoute: navigateToRoute
            )
            .navigationDestination(for: SettingsNavigationDestination.self) { destination in
                destinationView(destination)
            }
        }
        .task {
            applyIncomingDestinationIfNeeded()
        }
        .onChange(of: incomingDestination) {
            applyIncomingDestinationIfNeeded()
        }
        .sheet(isPresented: $isSubscriptionPresented) {
            SubscriptionSheet()
        }
    }

    init(
        incomingDestination: Binding<SettingsNavigationDestination?> = .constant(nil),
        navigateToRoute: @escaping (IncomesRoute) -> Void = { _ in
            // no-op
        }
    ) {
        _incomingDestination = incomingDestination
        self.navigateToRoute = navigateToRoute
    }
}

private extension SettingsNavigationView {
    var debugTagSelectionBinding: Binding<Tag.ID?> {
        .init(
            get: {
                guard case .debugTag(let tagID) = path.last else {
                    return nil
                }
                return tagID
            },
            set: { tagID in
                guard let tagID else {
                    return
                }
                path.append(.debugTag(tagID))
            }
        )
    }

    @ViewBuilder
    func destinationView(_ destination: SettingsNavigationDestination) -> some View {
        switch destination {
        case .root:
            EmptyView()
        case .advanced:
            SettingsAdvancedListView(navigateToRoute: navigateToRoute)
        case .subscription:
            StoreListView()
        case .notifications:
            SettingsNotificationsView()
        case .announcements(let id):
            RemoteAnnouncementsView(announcementID: id)
        case .license:
            LicenseView()
        case .debug, .debugDiagnostics, .debugNaturalLanguageSearch, .debugAllItems, .debugAllTags, .debugTag:
            debugDestinationView(destination)
        }
    }

    @ViewBuilder
    func debugDestinationView(_ destination: SettingsNavigationDestination) -> some View {
        switch destination {
        case .debug:
            DebugNavigationView(navigateToDestination: navigateToDestination)
        case .debugDiagnostics:
            DebugDiagnosticsView()
        case .debugNaturalLanguageSearch:
            #if DEBUG
            DebugNaturalLanguageSearchView()
                .toolbar {
                    ToolbarItem {
                        CloseButton()
                    }
                }
            #else
            EmptyView()
            #endif
        case .debugAllItems:
            DebugAllItemsView()
        case .debugAllTags:
            DebugAllTagsView(
                selection: debugTagSelectionBinding
            )
        case .debugTag(let tagID):
            DebugTagItemListView(tagID: tagID)
        default:
            EmptyView()
        }
    }

    func applyIncomingDestinationIfNeeded() {
        guard let incomingDestination else {
            return
        }
        if incomingDestination == .subscription {
            isSubscriptionPresented = true
        } else {
            if incomingDestination == .notifications {
                isSubscriptionPresented = false
            }
            path = navigationPath(for: incomingDestination)
        }
        self.incomingDestination = nil
    }

    func navigateToDestination(
        _ destination: SettingsNavigationDestination
    ) {
        path.append(destination)
    }

    func navigationPath(
        for destination: SettingsNavigationDestination
    ) -> [SettingsNavigationDestination] {
        switch destination {
        case .root:
            []
        case .subscription,
             .notifications,
             .announcements,
             .license,
             .advanced:
            [destination]
        case .debug:
            [.advanced, .debug]
        case .debugAllItems,
             .debugDiagnostics,
             .debugNaturalLanguageSearch,
             .debugAllTags,
             .debugTag:
            [.advanced, .debug, destination]
        }
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    SettingsNavigationView()
}
