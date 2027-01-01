#if os(iOS)
import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

extension ShareItemStoreAccessTests {
    @Test
    func ownerWatchAndNotificationReadsObserveCommittedSharedItem() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let host = container.mainContext
        let referenceDate = shiftedDate("2000-01-01T12:00:00Z")
        let paymentDate = shiftedDate("2000-01-20T12:00:00Z")
        var settings = NotificationSettings()
        settings.thresholdAmount = 100
        #expect(try WatchSyncOperations.recentItemWires(context: host, baseDate: referenceDate).isEmpty)
        #expect(try UpcomingPaymentOperations.build(context: host, settings: settings, now: referenceDate).isEmpty)
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let authorization = try access.extensionAuthorization(installation: "build1")
        let outcome = try access.withExtensionWriter(
            installation: "build1", authorization: authorization.generation
        ) { context in
            try ItemCreationOperations.createAndSaveWithOutcome(
                context: context,
                input: .init(
                    date: paymentDate, content: "Shared payment", income: 0, outgo: 500, category: "Bills"
                ),
                repeatMonthSelections: []
            ).outcome
        }
        #expect(outcome.followUpHints.contains(.refreshNotificationSchedule))
        #expect(outcome.followUpHints.contains(.refreshWatchSnapshot))
        let wires = try WatchSyncOperations.recentItemWires(context: host, baseDate: referenceDate)
        #expect(wires.first?.content == "Shared payment")
        #expect(wires.first?.outgo == 500)
        let payments = try UpcomingPaymentOperations.build(context: host, settings: settings, now: referenceDate)
        #expect(payments.first?.item.content == "Shared payment")
        #expect(!host.hasChanges)
    }
}
#endif
