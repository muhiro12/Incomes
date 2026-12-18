#if os(macOS)
import AppKit
import MHPlatform
import SwiftData
import SwiftUI

struct IncomesMCPSettingsView: View {
    private static let clipboardLifetime: TimeInterval = 60

    @Environment(\.modelContext)
    private var context
    @Environment(MHLoggingBootstrap.self)
    private var logging
    @Environment(NotificationService.self)
    private var notificationService
    @Environment(IncomesRouteInbox.self)
    private var inbox
    @Environment(\.scenePhase)
    private var scenePhase

    @State private var access = IncomesLocalMCPAccess()
    @State private var copied = false

    var body: some View {
        List {
            connectionSection
            if let display = access.display {
                result(display)
            }
        }
        .navigationTitle(Text(verbatim: "MCP"))
        .sheet(isPresented: .constant(access.approval != nil)) {
            IncomesMCPApprovalView(access: access)
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background {
                access.stop()
            }
        }
        .onDisappear {
            access.stop()
        }
        .toolbar {
            ToolbarItem {
                CloseButton()
            }
        }
    }

    private var connectionSection: some View {
        Section {
            accessNotice
            Text(verbatim: IncomesLocalMCPServer.endpoint)
                .textSelection(.enabled)
            if access.isRunning {
                if let token = access.token {
                    Button {
                        copyToken(token)
                    } label: {
                        if copied {
                            Label("Copy Token Again", systemImage: "checkmark")
                        } else {
                            Label("Copy Access Token", systemImage: "doc.on.doc")
                        }
                    }
                }
                Button("Stop MCP") {
                    access.stop()
                }
            } else {
                Button("Start MCP") {
                    start()
                }
                if access.failed {
                    Text("Couldn’t start MCP. Check that the port is available.")
                }
            }
        }
    }

    private var accessNotice: some View {
        VStack(alignment: .leading) {
            Text("A client on this Mac can read all ledgers for 10 minutes or until you leave this screen.")
            Text(
                """
                Only share the token with a trusted client. It can add items and rename ledgers \
                without further confirmation.
                """
            )
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func result(_ display: IncomesLocalMCPAccess.Display) -> some View {
        if let first = access.models.first {
            let identifier = first.ledgerIdentifier
            Group {
                switch display {
                case .item:
                    IntentItemSection()
                        .environment(first)
                case .list:
                    IntentItemListSection(access.models)
                case .charts:
                    IntentChartSectionGroup(.items(.idsAre(access.models.map(\.id)), ledgerIdentifier: identifier))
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

    private func start() {
        copied = false
        access.start(.init(
            context: context,
            notificationService: notificationService,
            logging: logging,
            inbox: inbox
        ))
    }

    private func copyToken(_ token: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        pasteboard.setString(token, forType: .string)
        let version = pasteboard.changeCount
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.clipboardLifetime))
            if pasteboard.changeCount == version {
                pasteboard.clearContents()
            }
        }
        copied = true
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    NavigationStack {
        IncomesMCPSettingsView()
    }
}
#endif
