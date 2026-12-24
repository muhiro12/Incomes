import Foundation
import TipKit

@MainActor
@Observable
final class IncomesTipController {
    private(set) var isConfigured = false

    func configureIfNeeded(hideAllTipsForTesting: Bool = false) throws {
        guard isConfigured == false else {
            return
        }
        #if os(macOS) && DEBUG
        let location = Tips.ConfigurationOption.DatastoreLocation.url(
            URL.applicationSupportDirectory.appendingPathComponent("Incomes-Development.tips")
        )
        #else
        let location = Tips.ConfigurationOption.DatastoreLocation.applicationDefault
        #endif
        try Tips.configure([.displayFrequency(.immediate), .datastoreLocation(location)])
        if hideAllTipsForTesting {
            Tips.hideAllTipsForTesting()
        }
        isConfigured = true
    }

    func refreshHasAnyItems(_ hasAnyItems: Bool) {
        CreateItemTip.hasAnyItems = hasAnyItems
    }

    func donateDidOpenCreateForm() {
        IncomesTipEvents.didOpenCreateForm.sendDonation()
    }

    func donateDidEnableRepeat() {
        IncomesTipEvents.didEnableRepeat.sendDonation()
    }

    func donateDidOpenMonth() {
        IncomesTipEvents.didOpenMonth.sendDonation()
    }

    func donateDidViewItemList() {
        IncomesTipEvents.didViewItemList.sendDonation()
    }

    func donateDidOpenItemDetail() {
        IncomesTipEvents.didOpenItemDetail.sendDonation()
    }

    func donateDidOpenSearch() {
        IncomesTipEvents.didOpenSearch.sendDonation()
    }

    func donateDidApplySearch() {
        IncomesTipEvents.didApplySearch.sendDonation()
    }

    func donateDidOpenSubscription() {
        IncomesTipEvents.didOpenSubscription.sendDonation()
    }

    func donateDidOpenYearlyDuplication() {
        IncomesTipEvents.didOpenYearlyDuplication.sendDonation()
    }

    func resetTips(hasAnyItems: Bool) throws {
        try Tips.resetDatastore()
        refreshHasAnyItems(hasAnyItems)
    }
}
