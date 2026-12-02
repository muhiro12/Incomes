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
    func rawValue_round_trips_settings_values() throws {
        var original = NotificationSettings()
        original.isEnabled = false
        original.thresholdAmount = 1_234.56
        original.daysBeforeDueDate = 5
        original.notifyTime = try #require(
            Calendar.current.date(
                bySettingHour: 7,
                minute: 15,
                second: 0,
                of: shiftedDate("2024-01-01T00:00:00Z")
            )
        )

        let encoded = original.rawValue
        let decoded = try #require(NotificationSettings(rawValue: encoded))

        #expect(decoded.isEnabled == original.isEnabled)
        #expect(decoded.thresholdAmount == original.thresholdAmount)
        #expect(decoded.daysBeforeDueDate == original.daysBeforeDueDate)
        #expect(abs(decoded.notifyTime.timeIntervalSince1970 - original.notifyTime.timeIntervalSince1970) < 0.001)
    }

    @Test
    func rawValue_returns_nil_for_invalid_payload() {
        let decoded = NotificationSettings(rawValue: "not-json")
        #expect(decoded == nil)
    }
}
