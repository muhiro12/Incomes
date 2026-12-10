import Foundation
import IncomesLibrary
import MHPlatformCore
import Testing

@MainActor
struct RemoteAnnouncementStoreTests {
    private let fetchedAt = Date(timeIntervalSince1970: 1_000)

    @Test
    func displaysLocalizedNoticesWithinPublicationAndFreshnessWindows() throws {
        let store = IncomesAnnouncements.makeStore()
        let feed = try decodeFeed()
        store.receive(.init(value: .value(feed), fetchedAt: fetchedAt))

        func titles(_ offset: TimeInterval, version: String = "6.4") -> [String] {
            store.visibleAnnouncements(
                installedVersion: MHAppVersion(version),
                at: fetchedAt.addingTimeInterval(offset),
                appLanguage: "ja",
                preferredLanguages: ["ja-JP"]
            )
            .map(\.title)
        }

        #expect(titles(-1).isEmpty)
        #expect(titles(0) == ["General"])
        #expect(titles(1) == ["月額プラン", "General"])
        #expect(titles(1, version: "6.3") == ["General"])
        #expect(titles(2) == ["General"])
        #expect(titles(86_400).isEmpty)
    }

    @Test
    func aWithdrawalOrInvalidSectionClearsAnEarlierNotice() throws {
        let feed = try decodeFeed()
        let empty = try JSONDecoder().decode(
            MHAnnouncementFeed.self,
            from: Data(#"{"schemaVersion":1,"defaultLanguage":"en","items":[]}"#.utf8)
        )
        let replacements: [MHRemoteConfigSection<MHAnnouncementFeed>] = [
            .missing, .invalid(CocoaError(.coderReadCorrupt)), .value(empty)
        ]
        for replacement in replacements {
            let store = IncomesAnnouncements.makeStore()
            let original = MHRemoteConfigResponse(value: MHRemoteConfigSection.value(feed), fetchedAt: fetchedAt)
            store.receive(original)
            let newer = fetchedAt.addingTimeInterval(1)
            store.receive(.init(value: replacement, fetchedAt: newer))
            let visible = store.visibleAnnouncements(
                installedVersion: nil, at: newer, appLanguage: "en", preferredLanguages: ["en"]
            )
            #expect(visible.isEmpty)
        }
    }

    @Test(arguments: [("es", "Plan mensual en México"), ("es-ES", "Plan mensual"), ("ja", "月額プラン")])
    func appLanguagePreservesThePreferredRegionalTranslation(appLanguage: String, expected: String) throws {
        let store = IncomesAnnouncements.makeStore()
        store.receive(.init(value: .value(try decodeFeed()), fetchedAt: fetchedAt))
        let notices = store.visibleAnnouncements(
            installedVersion: MHAppVersion("6.4"),
            at: fetchedAt.addingTimeInterval(1),
            appLanguage: appLanguage,
            preferredLanguages: ["en-GB", "es-MX"]
        )
        #expect(notices.first?.title == expected)
    }

    @Test
    func readStateSurvivesRelaunchAndInvalidResponsesUntilWithdrawal() throws {
        let suite = "RemoteAnnouncementStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
        }
        let preferences = MHPreferenceStore(userDefaults: defaults)
        let feed = try decodeFeed()
        let response = MHRemoteConfigResponse(value: MHRemoteConfigSection.value(feed), fetchedAt: fetchedAt)
        let visible = feed.visibleAnnouncements(
            installedVersion: MHAppVersion("6.4"),
            at: fetchedAt.addingTimeInterval(1),
            preferredLanguages: ["en"]
        )
        let original = IncomesAnnouncements(preferences: preferences)
        original.receive(response)
        #expect(original.unreadCount(in: visible) == 2)
        original.markAsRead("plan")
        #expect(original.unreadCount(in: visible) == 1)

        let reopened = IncomesAnnouncements(preferences: preferences)
        reopened.receive(.init(value: .invalid(CocoaError(.coderReadCorrupt)), fetchedAt: fetchedAt))
        reopened.receive(response)
        #expect(reopened.unreadCount(in: visible) == 1)
        reopened.markAsRead("general")
        #expect(reopened.unreadCount(in: visible) == 0)

        let remainingJSON = """
        {"schemaVersion":1,"defaultLanguage":"en","items":[
          {"id":"general","localizations":{"en":{"title":"General","body":"Updated"}}}
        ]}
        """
        let remaining = try JSONDecoder().decode(
            MHAnnouncementFeed.self,
            from: Data(remainingJSON.utf8)
        )
        reopened.receive(.init(value: .value(remaining), fetchedAt: fetchedAt))
        reopened.markAsRead("plan")
        reopened.receive(response)
        #expect(reopened.unreadCount(in: visible) == 1)

        reopened.receive(.init(value: .missing, fetchedAt: fetchedAt))
        reopened.receive(response)
        #expect(reopened.unreadCount(in: visible) == 2)
    }

    @Test
    func reminderRequiresVisibilityAtBothEndsAndPreservesReadAndDeliveryHistorySeparately() throws {
        let suite = "reminder.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = MHPreferenceStore(userDefaults: defaults)
        let response = MHRemoteConfigResponse(
            value: MHRemoteConfigSection.value(try decodeFeed()), fetchedAt: fetchedAt
        )
        func load() -> IncomesAnnouncements {
            let announcements = IncomesAnnouncements(preferences: preferences)
            announcements.receive(response)
            return announcements
        }
        func candidates(_ announcements: IncomesAnnouncements, after delay: TimeInterval = 1) -> [String] {
            announcements.reminderCandidates(at: fetchedAt.addingTimeInterval(delay)) { date in
                announcements.store.visibleAnnouncements(
                    installedVersion: MHAppVersion("6.4"), at: date, appLanguage: "en", preferredLanguages: ["en"]
                )
            }
            .map(\.id)
        }
        let announcements = load()
        #expect(candidates(announcements) == ["general"])
        #expect(candidates(announcements, after: 3_600).isEmpty)
        let deadline = fetchedAt.addingTimeInterval(1 + IncomesAnnouncements.reminderDelay)
        announcements.rememberReservation(ids: ["general"], date: deadline)
        let reopened = load()
        reopened.reconcileReservation(at: fetchedAt, isPending: true, deliveredIDs: [])
        #expect(candidates(reopened) == ["general"])
        reopened.rememberReservation(ids: ["general"], date: deadline)
        reopened.suppressForegroundReservation(date: deadline)
        reopened.reconcileReservation(at: deadline, isPending: false, deliveredIDs: [])
        #expect(candidates(reopened) == ["general"])
        reopened.rememberReservation(ids: ["general"], date: deadline)
        reopened.reconcileReservation(at: deadline, isPending: false, deliveredIDs: [])
        #expect(candidates(load()).isEmpty)
        let afterReconciliation = load()
        afterReconciliation.suppressForegroundReservation(date: deadline)
        #expect(candidates(afterReconciliation) == ["general"])
        afterReconciliation.rememberReservation(ids: ["general"], date: deadline)
        afterReconciliation.reconcileReservation(at: deadline, isPending: false, deliveredIDs: ["general"])
        afterReconciliation.suppressForegroundReservation(date: deadline)
        #expect(candidates(load()).isEmpty)
        let visible = reopened.store.visibleAnnouncements(
            installedVersion: nil, at: fetchedAt, appLanguage: "en", preferredLanguages: ["en"]
        )
        #expect(reopened.unreadCount(in: visible) == 1)
    }

    private func decodeFeed() throws -> MHAnnouncementFeed {
        let json = """
        {"schemaVersion":1,"defaultLanguage":"en","items":[
          {"id":"plan","startsAt":1001,"endsAt":1002,"minimumVersion":"6.4",
           "localizations":{"en":{"title":"Monthly plan","body":"Plan update"},
                            "es":{"title":"Plan mensual","body":"Aviso"},
                            "es-MX":{"title":"Plan mensual en México","body":"Aviso"},
                            "ja":{"title":"月額プラン","body":"プランのお知らせ"}}},
          {"id":"general","localizations":{"en":{"title":"General","body":"General notice"}}}
        ]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try decoder.decode(MHAnnouncementFeed.self, from: Data(json.utf8))
    }
}
