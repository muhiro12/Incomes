import MHPlatform
import SwiftUI

struct ActiveAnnouncements<Content: View>: View {
    @Environment(RemoteConfigurationService.self)
    private var remoteConfigurationService

    @ViewBuilder let content: ([MHAnnouncement], Int) -> Content

    var body: some View {
        TimelineView(.everyMinute) { _ in
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            let announcements = remoteConfigurationService.announcements.store.visibleAnnouncements(
                installedVersion: version.flatMap(MHAppVersion.init),
                at: .now,
                appLanguage: Bundle.main.preferredLocalizations.first,
                preferredLanguages: Locale.preferredLanguages
            )
            content(announcements, remoteConfigurationService.announcements.unreadCount(in: announcements))
        }
    }
}
