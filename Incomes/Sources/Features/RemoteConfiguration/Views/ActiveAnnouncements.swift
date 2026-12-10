import MHPlatform
import SwiftUI

struct ActiveAnnouncements<Content: View>: View {
    @Environment(RemoteConfigurationService.self)
    private var remoteConfigurationService

    @ViewBuilder let content: ([MHAnnouncement], Int) -> Content

    var body: some View {
        TimelineView(.everyMinute) { _ in
            let announcements = remoteConfigurationService.visibleAnnouncements(at: .now)
            content(announcements, remoteConfigurationService.announcements.unreadCount(in: announcements))
        }
    }
}
