//
//  ContentView.swift
//  Watch
//
//  Created by Hiromu Nakano on 2025/09/15.
//

import MHPreferences
import MHPreferencesUI
import SwiftData
import SwiftUI

struct ContentView {
    @Environment(\.modelContext)
    private var context
    @Environment(\.scenePhase)
    private var scenePhase

    @Query(.defaultLedgerItems(.dateIsAfter(Date.now), order: .forward))
    private var upcomingCandidates: [Item]
    @State private var phoneSyncClient = PhoneSyncClient.shared
    @State private var model: WatchHomeScreenModel = .init()
}

extension ContentView: View {
    var body: some View {
        @Bindable var model = model

        NavigationStack {
            homeList(model: model)
                .navigationTitle("Incomes")
        }
        .sheet(isPresented: $model.isSettingsPresented) {
            #if DEBUG
            if WatchScreenshotSupport.presentsItems {
                WatchScreenshotItemsView()
            } else {
                NavigationStack {
                    SettingsListView()
                }
            }
            #else
            NavigationStack {
                SettingsListView()
            }
            #endif
        }
        .task {
            #if DEBUG
            guard !WatchScreenshotSupport.isEnabled else {
                model.isSettingsPresented = WatchScreenshotSupport.presentsSettings
                return
            }
            #endif

            await reloadRecentMonthsIfNeeded(
                trigger: .initial
            )
        }
        .task(id: phoneSyncClient.snapshotRefreshSignalID) {
            guard phoneSyncClient.snapshotRefreshSignalID != nil else {
                return
            }

            await reloadRecentMonthsIfNeeded(
                trigger: .phoneMutation
            )
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }

            await reloadRecentMonthsIfNeeded(
                trigger: .foreground
            )
        }
    }
}

private extension ContentView {
    func homeList(
        model: WatchHomeScreenModel
    ) -> some View {
        List {
            upcomingSection(model: model)
            syncStatusSection(model: model)
            browseSection()
            settingsSection(model: model)
        }
    }

    @ViewBuilder
    func upcomingSection(
        model: WatchHomeScreenModel
    ) -> some View {
        let nextItems = model.nextUpcomingItems(
            from: upcomingCandidates
        )
        let laterItems = model.laterUpcomingItems(
            from: upcomingCandidates
        )

        Section {
            if nextItems.isEmpty {
                ContentUnavailableView(
                    "No Upcoming Items In Range",
                    systemImage: "calendar.badge.exclamationmark",
                    description: Text("The synced watch range does not include any future items right now.")
                )
            } else {
                ForEach(nextItems) { item in
                    WatchItemRow(item: item, showsDate: false)
                }
            }
        } header: {
            VStack(alignment: .leading) {
                Text("Default Ledger")
                if let nextDate = model.nextUpcomingDate(from: upcomingCandidates) {
                    LabeledContent("Next") {
                        Text(nextDate, format: .dateTime.weekday().month().day())
                    }
                } else {
                    Text("Next")
                }
            }
        }

        if !laterItems.isEmpty {
            Section("Later") {
                ForEach(laterItems) { item in
                    WatchItemRow(item: item)
                }
            }
        }
    }

    @ViewBuilder
    func syncStatusSection(
        model: WatchHomeScreenModel
    ) -> some View {
        Section {
            syncStatusSummary(model: model)
            syncTimestamp(model: model)
            reloadButton(model: model)
        } header: {
            Text("Sync")
        } footer: {
            syncGuidance(model: model)
        }
    }

    func reloadButton(model: WatchHomeScreenModel) -> some View {
        Button {
            Task { @MainActor in
                await reloadRecentMonthsIfNeeded(
                    trigger: .manual
                )
            }
        } label: {
            if model.isReloading {
                ProgressView()
            } else {
                Label("Reload", systemImage: "arrow.trianglehead.clockwise")
            }
        }
        .disabled(model.isReloading)
    }

    func browseSection() -> some View {
        Section {
            NavigationLink {
                WatchBrowseListView()
            } label: {
                Label("Browse", systemImage: "square.grid.2x2")
            }
        }
    }

    func settingsSection(
        model: WatchHomeScreenModel
    ) -> some View {
        Section {
            Button("Settings", systemImage: "gear") {
                model.isSettingsPresented = true
            }
        }
    }

    func reloadRecentMonthsIfNeeded(
        trigger: WatchHomeScreenModel.ReloadTrigger
    ) async {
        #if DEBUG
        guard !WatchScreenshotSupport.isEnabled else {
            return
        }
        #endif

        guard model.beginReload(trigger: trigger) else {
            return
        }

        await phoneSyncClient.activate()
        repeat {
            let reply = await WatchDataSyncer.syncRecentMonths(context: context)
            model.finishReload(with: reply)
        } while model.isReloading
    }

    func syncFailureTitle(
        for failure: WatchSyncFailure
    ) -> LocalizedStringKey {
        if failure.phase.isConnectivityFailure {
            return "iPhone Unreachable"
        }
        return "Sync Failed"
    }

    func syncFailureSystemImage(
        for failure: WatchSyncFailure
    ) -> String {
        if failure.phase.isConnectivityFailure {
            return "iphone.slash"
        }
        return "exclamationmark.triangle"
    }

    func syncFailureRecoveryText(
        for failure: WatchSyncFailure
    ) -> LocalizedStringKey {
        if failure.phase.isConnectivityFailure {
            return "Bring your iPhone nearby, then try Reload again."
        }
        return "Open the paired iPhone app, then try Reload again."
    }

    @ViewBuilder
    func syncStatusSummary(
        model: WatchHomeScreenModel
    ) -> some View {
        switch model.syncStatus {
        case .idle:
            Label("Not Synced Yet", systemImage: "iphone.slash")
        case .reloading:
            Label("Reloading", systemImage: "arrow.trianglehead.clockwise")
        case let .failed(failure):
            Label(syncFailureTitle(for: failure), systemImage: syncFailureSystemImage(for: failure))
            Text(failure.message)
        case .emptySuccess:
            Label("No Recent Items", systemImage: "checkmark.circle")
        case .success:
            Label("Synced", systemImage: "checkmark.circle")
        }
    }

    @ViewBuilder
    func syncGuidance(model: WatchHomeScreenModel) -> some View {
        switch model.syncStatus {
        case .idle:
            Text("Open the paired iPhone app if recent items do not appear.")
        case .reloading:
            Text("Syncing recent months from your iPhone.")
        case let .failed(failure):
            Text(syncFailureRecoveryText(for: failure))
        case .emptySuccess:
            Text("Recent month sync completed without returning any items.")
        case .success:
            Text("Recent items are up to date on Apple Watch.")
        }
    }

    @ViewBuilder
    func syncTimestamp(
        model: WatchHomeScreenModel
    ) -> some View {
        if let syncReferenceDate = model.lastSuccessfulSyncAt ?? model.lastSyncAttemptAt {
            let timestampTitle: LocalizedStringKey = model.lastSuccessfulSyncAt == nil
                ? "Last Attempt"
                : "Last Updated"

            LabeledContent(timestampTitle) {
                Text(
                    syncReferenceDate.formatted(
                        .dateTime.month().day().hour().minute()
                    )
                )
                .foregroundStyle(.secondary)
            }
            .font(.footnote)
        }
    }
}

#Preview {
    WatchPreview {
        ContentView()
    }
}
