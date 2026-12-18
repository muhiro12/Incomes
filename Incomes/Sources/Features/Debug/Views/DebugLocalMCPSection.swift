#if os(macOS)
import AppKit
import MHPlatform
import SwiftData
import SwiftUI

struct DebugLocalMCPSection: View {
    private static let clipboardLifetime: TimeInterval = 60

    @Environment(\.modelContext)
    private var context
    @Environment(MHLoggingBootstrap.self)
    private var logging
    @Environment(NotificationService.self)
    private var notificationService
    @Environment(IncomesRouteInbox.self)
    private var inbox
    @State private var copied = false

    let access: IncomesLocalMCPAccess

    var body: some View {
        Section {
            if access.isRunning {
                if let token = access.token {
                    Text(verbatim: IncomesLocalMCPServer.endpoint)
                        .textSelection(.enabled)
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
        } header: {
            Text(verbatim: "MCP")
        } footer: {
            VStack(alignment: .leading) {
                Text("A client on this Mac can read all ledgers for 10 minutes or until you leave this screen.")
                Text("Only share it with a trusted client. Changes and file exports require approval here.")
            }
        }
        if let display = access.display {
            result(display)
        }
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
#endif
