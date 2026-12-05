import SwiftUI

struct RemoteAnnouncementsView: View {
    private static let visibilityThreshold = 0.01

    @Environment(RemoteConfigurationService.self)
    private var remoteConfigurationService

    var body: some View {
        ActiveAnnouncements { announcements, _ in
            if announcements.isEmpty {
                ContentUnavailableView("No Current Announcements", systemImage: "megaphone")
            } else {
                List(announcements) { announcement in
                    VStack(alignment: .leading) {
                        Text(verbatim: announcement.title)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(verbatim: announcement.body)
                            .textSelection(.enabled)
                            .onScrollVisibilityChange(threshold: Self.visibilityThreshold) { isVisible in
                                if isVisible {
                                    remoteConfigurationService.announcements.markAsRead(announcement.id)
                                }
                            }
                    }
                }
            }
        }
        .navigationTitle("Announcements")
    }
}
