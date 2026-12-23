extension IncomesMCPAction {
    static var catalog: [Self] {
        let actions: [Self] = [
            .openIncomes, .openLedger, .createItem, .updateItem, .deleteItem,
            .getAllItemsCount, .getItems, .getNextItemContent,
            .getNextItemDate, .getNextItem, .getNextItemNetIncome, .getNextItems, .getPreviousItemContent,
            .getPreviousItemDate, .getPreviousItem, .getPreviousItemNetIncome, .getPreviousItems,
            .getRepeatItemsCount, .getYearItemsCount, .createAndShowItem, .showCharts, .showItems,
            .showNextItem, .showNextItems, .showPreviousItem, .showPreviousItems, .showRecentItem,
            .showRecentItems, .showThisMonthCharts, .showThisMonthItems, .showUpcomingItem,
            .showUpcomingItems, .createLedger, .getLedgerBalance, .getLedgers, .renameLedger,
            .previewDataImport, .getYearlyDuplicationSourceYears, .getYearlyDuplicationTargetYears,
            .suggestYearlyDuplication, .getCategoryFacets, .getDuplicateTags, .getFilteredCategoryFacets,
            .getOrphanTags, .getTagDate, .getTagItems, .getTagYearStrings
        ]
        return actions.filter(\.isDiscoverable)
    }
}
