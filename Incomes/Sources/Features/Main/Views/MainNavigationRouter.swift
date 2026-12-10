//
//  MainNavigationRouter.swift
//  Incomes
//
//  Created by Codex on 2026/03/05.
//

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class MainNavigationRouter {
    let ledgerIdentifier: LedgerIdentifier

    var isCompactSidebarSelectionCleared = false

    private var selection = MainNavigationSelection() {
        didSet {
            isCompactSidebarSelectionCleared = false
        }
    }

    var yearTagID: Tag.ID? {
        selection.yearTagID
    }

    var selectedTag: Tag? {
        get {
            selection.selectedTag
        }
        set {
            selection.selectedTag = newValue
        }
    }

    var searchText = ""
    var predicate: ItemPredicate?
    var isSearchActive = false
    var isSearchPresented = false
    var appliesInitialSearchText = false
    var sheetRoute: MainNavigationSheetRoute?
    var fullScreenRoute: MainNavigationFullScreenRoute?
    var showsCoverNotificationSettings = false
    var settingsDestination: SettingsNavigationDestination?

    @ObservationIgnored private var needsInitialSelection = true

    var yearSelection: Tag.ID? {
        get {
            yearTagID
        }
        set {
            var next = selection
            guard next.selectYear(newValue) else {
                return
            }
            selection = next
            dismissItemDetail()
            clearSearchState()
        }
    }

    init(ledgerIdentifier: LedgerIdentifier = .default) {
        self.ledgerIdentifier = ledgerIdentifier
    }

    /// Initializes each router once so reappearing views keep the user's selection.
    func loadInitialState(
        restoredRoute: IncomesRoute?,
        context: ModelContext,
        date: Date = .now
    ) throws {
        guard needsInitialSelection else {
            return
        }
        selection = try MainNavigationOperations.initialSelection(
            context: context,
            restoredRoute: restoredRoute,
            date: date,
            ledgerIdentifier: ledgerIdentifier
        )
        needsInitialSelection = false
    }

    func handleIncomingRoute(
        _ route: IncomesRoute?,
        context: ModelContext
    ) throws {
        guard let route else {
            return
        }
        try apply(
            route: route,
            context: context
        )
        if route != .settingsNotifications {
            needsInitialSelection = false
        }
    }

    func navigate(
        to route: IncomesRoute,
        context: ModelContext
    ) throws {
        try apply(
            route: route,
            context: context
        )
    }

    func selectSearchPredicate(_ predicate: ItemPredicate?) {
        self.predicate = predicate
        dismissItemDetail()
        appliesInitialSearchText = false
    }

    func selectYearTagID(_ yearTagID: Tag.ID?) {
        selection = .init(yearTagID: yearTagID)
        dismissItemDetail()
        clearSearchState()
    }

    func beginSearch() {
        guard !isSearchActive else {
            return
        }
        isSearchActive = true
        dismissItemDetail()
    }

    func dismissSearch() {
        clearSearchState()
        dismissItemDetail()
    }
}

private extension MainNavigationRouter {
    func apply(
        route: IncomesRoute,
        context: ModelContext
    ) throws {
        if route == .settingsNotifications, fullScreenRoute != nil {
            showsCoverNotificationSettings = true
            return
        }
        let outcome = try MainNavigationOperations.execute(
            route: route,
            context: context,
            ledgerIdentifier: ledgerIdentifier
        )
        switch outcome {
        case let .destination(yearTagID, selectedTag):
            selectDestination(yearTagID: yearTagID, selectedTag: selectedTag)
        case let .search(query, predicate):
            settingsDestination = nil
            isSearchActive = true
            isSearchPresented = true
            searchText = query ?? ""
            self.predicate = predicate
            dismissItemDetail()
            appliesInitialSearchText = query?.isEmpty == false
        case .settings, .settingsSubscription, .settingsLicense, .settingsDebug, .settingsAnnouncements,
             .settingsNotifications:
            sheetRoute = .settings
            settingsDestination = settingsDestination(for: outcome)
        case .yearlyDuplication:
            settingsDestination = nil
            sheetRoute = .yearlyDuplication
        case .duplicateTags:
            settingsDestination = nil
            fullScreenRoute = .duplicateTags
        case .orphanTags:
            settingsDestination = nil
            fullScreenRoute = .orphanTags
        case .itemDetail(let itemID):
            settingsDestination = nil
            try presentItemDetail(itemID, context: context)
        }
    }

    private func settingsDestination(for outcome: MainNavigationRouteOutcome) -> SettingsNavigationDestination? {
        switch outcome {
        case .settings:
            .root
        case .settingsSubscription:
            .subscription
        case .settingsLicense:
            .license
        case .settingsDebug:
            .debug
        case .settingsNotifications:
            .notifications
        case .settingsAnnouncements(let id):
            .announcements(id)
        default:
            nil
        }
    }

    func selectDestination(yearTagID: Tag.ID?, selectedTag: Tag?) {
        settingsDestination = nil
        selection = .init(yearTagID: yearTagID, selectedTag: selectedTag)
        dismissItemDetail()
        clearSearchState()
    }

    func presentItemDetail(_ itemID: PersistentIdentifier, context: ModelContext) throws {
        guard let item = try ItemQueryOperations.item(context: context, persistentID: itemID),
              item.ledgerIdentifier == ledgerIdentifier else {
            return
        }
        let state = try MainNavigationOperations.loadState(
            context: context,
            date: item.localDate,
            ledgerIdentifier: ledgerIdentifier
        )
        selection = .init(yearTagID: state.yearTag?.persistentModelID, selectedTag: state.yearMonthTag)
        clearSearchState()
        sheetRoute = .itemDetail(itemID)
    }

    func dismissItemDetail() {
        guard let sheetRoute,
              case .itemDetail = sheetRoute else {
            return
        }
        self.sheetRoute = nil
    }

    func clearSearchState() {
        isSearchActive = false
        isSearchPresented = false
        searchText = ""
        predicate = nil
        appliesInitialSearchText = false
    }
}
