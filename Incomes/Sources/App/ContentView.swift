//
//  ContentView.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2020/04/08.
//

import MHPlatform
import SwiftUI

struct ContentView {
    @Environment(RemoteConfigurationService.self)
    private var remoteConfigurationService
    @Environment(MHAppRuntime.self)
    private var appRuntime
    @Environment(IncomesRoutePipeline.self)
    private var routePipeline

    #if os(iOS)
    @State private var subscriptionSyncTask: Task<Void, Never>?
    @State private var subscriptionSyncError = ""
    #endif
}

extension ContentView: View {
    var body: some View {
        LedgerWorkspaceView()
            .safeAreaInset(edge: .top) {
                if let decision = remoteConfigurationService.scheduledUpdates.evaluatedDecision {
                    RemoteUpdateStatusView(
                        decision: decision,
                        isLoading: remoteConfigurationService.isLoading,
                        retry: retryUpdateCheck,
                        openStore: openAppStore
                    )
                }
            }
            .alert(
                "Invalid Link",
                isPresented: invalidDeepLinkAlertBinding,
                presenting: routePipeline.lastParseFailureURL
            ) { _ in
                Button("OK", role: .cancel) {
                    routePipeline.clearLastParseFailure()
                }
            } message: { invalidURL in
                Text("Incomes could not open \(invalidURL.absoluteString)")
            }
            .onChange(of: appRuntime.premiumStatus, initial: true) {
                syncSubscriptionStateIfNeeded()
            }
            #if os(iOS)
            .alert(
                "Error",
                isPresented: Binding(
                    get: { !subscriptionSyncError.isEmpty },
                    set: { if !$0 { subscriptionSyncError = "" } }
                )
            ) {
                Button("Try Again") {
                    subscriptionSyncError = ""
                    syncSubscriptionStateIfNeeded()
                }
                Button("Cancel", role: .cancel) {
                    // The local preference is unchanged.
                }
            } message: {
                Text(verbatim: subscriptionSyncError)
            }
        #endif
    }
}

private extension ContentView {
    var invalidDeepLinkAlertBinding: Binding<Bool> {
        .init(
            get: {
                routePipeline.lastParseFailureURL != nil
            },
            set: { isPresented in
                if !isPresented {
                    routePipeline.clearLastParseFailure()
                }
            }
        )
    }

    func retryUpdateCheck() {
        Task {
            try? await remoteConfigurationService.load()
        }
    }

    func openAppStore() {
        if let appStoreURL = IncomesRemoteUpdateConfiguration.appStoreURL {
            #if os(macOS)
            NSWorkspace.shared.open(appStoreURL)
            #else
            UIApplication.shared.open(appStoreURL)
            #endif
        }
    }

    @MainActor
    func syncSubscriptionStateIfNeeded() {
        let access: SubscriptionStateOperations.SubscriptionAccess

        switch appRuntime.premiumStatus {
        case .unknown:
            access = .unknown
        case .inactive:
            access = .inactive
        case .active:
            access = .active
        }

        #if os(iOS)
        if case .unknown = access {
            return
        }
        subscriptionSyncTask?.cancel()
        subscriptionSyncTask = Task { @MainActor in
            do {
                try await remoteConfigurationService.scheduledUpdates.performEditingPolicyChange {
                    SubscriptionStateOperations.updateSubscriptionAccess(access, store: appRuntime.preferenceStore)
                }
            } catch is CancellationError {
                return
            } catch {
                subscriptionSyncError = error.localizedDescription
            }
        }
        #else
        SubscriptionStateOperations.updateSubscriptionAccess(
            access,
            store: appRuntime.preferenceStore
        )
        #endif
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    ContentView()
}
