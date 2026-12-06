//
//  NotificationSettingsTests.swift
//  IncomesLibraryTests
//
//  Created by Hiromu Nakano on 2025/10/11.
//

import Foundation
@testable import IncomesLibrary
import Testing

struct NotificationSettingsTests {
    @Test
    func rawValue_preserves_released_notification_settings() throws {
        let stored = """
        {"X7z8Lm4Q":false,"F3d2Tg9P":1234.56,"Q8w6Er7Y":5,"L2m9Tk1Z":7200.125}
        """
        let settings = try #require(NotificationSettings(rawValue: stored))
        let roundTrip = try #require(NotificationSettings(rawValue: settings.rawValue))
        let expectedAmount = Decimal(123_456) / 100
        for value in [settings, roundTrip] {
            #expect(!value.isEnabled)
            #expect(value.thresholdAmount == expectedAmount)
            #expect(value.daysBeforeDueDate == 5)
            #expect(value.notifyTime == Date(timeIntervalSinceReferenceDate: 7_200.125))
        }
    }

    @Test
    func rawValue_returns_nil_for_invalid_payload() {
        let decoded = NotificationSettings(rawValue: "not-json")
        #expect(decoded == nil)
    }
}
