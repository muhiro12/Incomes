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
                Text(IncomesLocalMCPAccess.clientWarning)
                if !access.permissions.grants.isEmpty {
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
        if !access.permissions.grants.isEmpty {
            Section("Allowed Clients") {
                ForEach(access.permissions.grants, id: \.client) { grant in
                    let client = grant.client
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
                            permissionStatus(grant)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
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

    @ViewBuilder
    private func permissionStatus(_ grant: IncomesMCPPermissions.Grant) -> some View {
        if let expiresAt = grant.expiresAt {
            TimelineView(.explicit([Date.now, expiresAt].sorted())) { context in
                if grant.isActive(at: context.date) {
                    Text("Allowed until \(expiresAt.formatted(date: .abbreviated, time: .shortened))")
                } else {
                    Text("Expired")
                }
            }
        } else {
            Text("Always Allowed")
        }
    }

    private func copyCommand(_ path: String) -> some View {
        Button {
            let quoted = path.replacingOccurrences(of: "'", with: "'\\''")
            let pasteboard = NSPasteboard.general
            pasteboard.prepareForNewContents(with: .currentHostOnly)
            let serverName = IncomesLocalMCPAccess.serverName
            copied = pasteboard.setString("codex mcp add \(serverName) -- '\(quoted)' --mcp", forType: .string)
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
