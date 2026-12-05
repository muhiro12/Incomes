import SwiftUI

struct SettingsNotificationDetailsRows: View {
    private enum Constants {
        static let dayOffsetRange = 0..<15
    }

    @Binding var notificationSettings: NotificationSettings

    var body: some View {
        SettingsNotificationAmountThresholdRow(
            thresholdAmount: $notificationSettings.thresholdAmount
        )
        Picker("Notify days before", selection: $notificationSettings.daysBeforeDueDate) {
            ForEach(Constants.dayOffsetRange, id: \.self) { dayOffset in
                SettingsNotificationDayOffsetLabel(dayOffset: dayOffset)
                    .tag(dayOffset)
            }
        }
        DatePicker(
            "Notify time",
            selection: $notificationSettings.notifyTime,
            displayedComponents: .hourAndMinute
        )
    }
}
