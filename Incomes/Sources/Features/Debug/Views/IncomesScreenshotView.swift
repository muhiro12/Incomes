#if DEBUG
import Foundation
import SwiftUI

/// Presents production navigation with a translated sample ledger and Premium appearance.
struct IncomesScreenshotView: View {
    private let platformEnvironment: IncomesPlatformEnvironment
    private let preferences: UserDefaults
    private let fixtures: SampleDataOperations.ScreenshotFixtures

    var body: some View {
        LedgerWorkspaceView()
            .incomesPreviewPlatformEnvironment(platformEnvironment)
            .environment(\.screenshotFixtures, fixtures)
            .defaultAppStorage(preferences)
            .preferredColorScheme(.light)
    }

    init() {
        do {
            let referenceDate = Date.now
            let capture = try IncomesSampleData.makePreviewContext { context in
                try SampleDataOperations.seedScreenshotAndSave(context: context, referenceDate: referenceDate)
            }
            platformEnvironment = capture.environment
            fixtures = capture.fixture
        } catch {
            preconditionFailure("Failed to prepare screenshot data: \(error)")
        }

        let suiteName = "Incomes.Screenshots.\(ProcessInfo.processInfo.processIdentifier)"
        guard let preferences = UserDefaults(suiteName: suiteName) else {
            preconditionFailure("Failed to prepare screenshot preferences")
        }
        preferences.removePersistentDomain(forName: suiteName)
        preferences.set(true, forKey: IncomesUserDefaultsKeys.Standard.isSubscribeOn.rawValue)
        preferences.set(false, forKey: IncomesUserDefaultsKeys.Standard.isICloudOn.rawValue)
        preferences.set(Locale.current.currency?.identifier ?? "USD",
                        forKey: IncomesUserDefaultsKeys.Standard.currencyCode.rawValue)
        self.preferences = preferences
    }
}
#endif
