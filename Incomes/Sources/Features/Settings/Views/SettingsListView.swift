import MHPlatform
import SwiftData
import SwiftUI

struct SettingsListView {
    @Environment(IncomesTipController.self)
    private var tipController

    @Environment(\.selectedLedgerIdentifier)
    private var selectedLedgerIdentifier

    @Query private var yearTags: [Tag]

    @AppStorage(\.isSubscribeOn)
    private var isSubscribeOn: Bool
    @AppStorage(\.isICloudOn)
    private var isICloudOn: Bool
    @AppStorage(\.currencyCode, default: "")
    private var currencyCode: String

    @State private var errorMessage: String?

    private let navigateToRoute: (IncomesRoute) -> Void

    init(
        navigateToRoute: @escaping (IncomesRoute) -> Void = { _ in
            // no-op
        }
    ) {
        self.navigateToRoute = navigateToRoute
        _yearTags = .init(.tags(.typeIs(.year)))
    }
}

extension SettingsListView: View {
    var body: some View {
        IncomesSheetForm {
            SettingsSubscriptionSection(
                isSubscribeOn: isSubscribeOn,
                isICloudOn: $isICloudOn,
                openSubscription: openSubscription
            )
            preferencesSection
            SettingsDataNavigationSection(
                selectedLedgerIdentifier: selectedLedgerIdentifier,
                duplicateYearItems: duplicateYearItems
            )
            Section {
                #if os(macOS)
                NavigationLink {
                    IncomesMCPSettingsView()
                } label: {
                    Label {
                        Text(verbatim: "MCP")
                    } icon: {
                        Image(systemName: "link")
                    }
                }
                #endif
                NavigationLink(value: SettingsNavigationDestination.advanced) {
                    Label("Advanced", systemImage: "gearshape.2")
                }
            }
            aboutSection
            #if os(iOS)
            ShortcutsLinkSection()
            #endif
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Settings")
        .messageAlert($errorMessage)
        .toolbar {
            ToolbarItem {
                CloseButton()
            }
        }
    }
}

private extension SettingsListView {
    var appVersionText: String? {
        guard let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
              let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        else {
            return nil
        }
        return "\(version) (\(build))"
    }

    var aboutSection: some View {
        SettingsAboutSection(
            openLicense: {
                navigateToRoute(.settingsLicense)
            },
            onError: { message in
                errorMessage = message
            },
            versionText: appVersionText
        )
    }

    var preferencesSection: some View {
        Section("Preferences") {
            Picker("Currency Code", selection: $currencyCode) {
                ForEach(CurrencyCode.allCases, id: \.rawValue) { code in
                    Text(code.displayName)
                }
            }
            NavigationLink(value: SettingsNavigationDestination.notifications) {
                Label("Push notification settings", systemImage: "bell.badge")
            }
            Button("Show tips again", action: resetTips)
        }
    }

    func resetTips() {
        do {
            try tipController.resetTips(hasAnyItems: !yearTags.isEmpty)
        } catch {
            assertionFailure(error.localizedDescription)
        }
    }

    func duplicateYearItems() {
        tipController.donateDidOpenYearlyDuplication()
        navigateToRoute(.yearlyDuplication)
    }

    func openSubscription() {
        tipController.donateDidOpenSubscription()
        navigateToRoute(.settingsSubscription)
    }
}
