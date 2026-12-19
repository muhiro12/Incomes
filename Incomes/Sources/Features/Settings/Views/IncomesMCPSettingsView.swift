#if os(macOS)
import AppKit
import SwiftUI

struct IncomesMCPSettingsView: View {
    let access: IncomesLocalMCPAccess

    @State private var copied = false

    var body: some View {
        Form {
            connection
            clients
        }
        .navigationTitle(Text(verbatim: "MCP"))
        .toolbar {
            ToolbarItem {
                CloseButton()
            }
        }
    }

    private var connection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { access.enabled },
                set: { $0 ? access.enable() : access.disable() }
            )) {
                Text(verbatim: "MCP")
            }
            if access.enabled, let path = Bundle.main.executablePath {
                copyCommand(path)
                Text("Run the command once in Terminal. Keep Incomes open while using MCP.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            if access.failed {
                Text("Couldn’t update MCP settings. Try again.")
            }
            VStack(alignment: .leading) {
                Text("MCP clients can read all ledgers, add items and rename ledgers without asking again.")
                if !access.permissions.clients.isEmpty {
                    Text("Turning off MCP revokes access for all clients.")
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var clients: some View {
        if !access.permissions.clients.isEmpty {
            Section("Allowed Clients") {
                ForEach(access.permissions.clients, id: \.self) { client in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(verbatim: client.identifier)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack {
                                Text("Team ID")
                                Text(verbatim: client.team)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Revoke Access", role: .destructive) {
                            access.revoke(client)
                        }
                    }
                }
            }
        }
    }

    init(access: IncomesLocalMCPAccess = .shared) {
        self.access = access
    }

    private func copyCommand(_ path: String) -> some View {
        Button {
            let quoted = path.replacingOccurrences(of: "'", with: "'\\''")
            let pasteboard = NSPasteboard.general
            pasteboard.prepareForNewContents(with: .currentHostOnly)
            copied = pasteboard.setString("codex mcp add incomes -- '\(quoted)' --mcp", forType: .string)
        } label: {
            if copied {
                Label("Copied", systemImage: "checkmark")
            } else {
                Label("Copy Codex Setup Command", systemImage: "doc.on.doc")
            }
        }
    }
}
#endif
