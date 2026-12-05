import SwiftUI

struct SettingsAboutSection: View {
    let openLicense: () -> Void
    let onError: (String) -> Void
    let versionText: String?

    var body: some View {
        Section("About") {
            announcementsLink
            SettingsNavigationRowButton(
                title: "License",
                systemImage: "doc.text",
                accessibilityHint: "Opens license information.",
                action: openLicense
            )
            if let versionText {
                LabeledContent("Version", value: versionText)
                    .contextMenu {
                        CopyTextContextMenuButton(
                            "Copy Version",
                            text: versionText
                        )
                    }
            }
        }

        Section("Privacy") {
            AdsPrivacyOptionsButton(onError: onError)
            if let policyURL = IncomesPrivacyConfiguration.policyURL {
                Link("Privacy Policy", destination: policyURL)
            }
        }
    }

    private var announcementsLink: some View {
        ActiveAnnouncements { _, unreadCount in
            NavigationLink {
                RemoteAnnouncementsView()
            } label: {
                Label("Announcements", systemImage: "megaphone")
            }
            .badge(unreadCount)
        }
    }
}
