import SwiftUI

struct RemoteAnnouncementsView: View {
    var body: some View {
        ActiveAnnouncements { announcements in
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
                    }
                }
            }
        }
        .navigationTitle("Announcements")
    }
}
