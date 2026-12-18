import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var catalog: [Self] {
        var actions: [Self] = [
            .openIncomes, .openIncomesRoute, .openLedger, .createItem,
            .createScheduledItem, .deleteItem, .recalculateBalances, .updateItem,
            .getAllItemsCount, .getItems, .getNextItemContent, .getNextItemDate,
            .getNextItem, .getNextItemNetIncome, .getNextItems, .getPreviousItemContent,
            .getPreviousItemDate, .getPreviousItem, .getPreviousItemNetIncome, .getPreviousItems,
            .getRepeatItemsCount, .getYearItemsCount, .createAndShowItem, .showCharts,
            .showItems, .showNextItem, .showNextItems, .showPreviousItem,
            .showPreviousItems, .showRecentItem, .showRecentItems, .showThisMonthCharts,
            .showThisMonthItems, .showUpcomingItem, .showUpcomingItems, .assignUnassignedItems,
            .createLedger, .getLedgerBalance, .getLedgers, .getUnassignedItems,
            .renameLedger, .exportData, .importData, .previewDataImport,
            .applyYearlyDuplication, .getYearlyDuplicationSourceYears, .getYearlyDuplicationTargetYears,
            .previewYearlyDuplication,
            .suggestYearlyDuplication, .deleteOrphanTags, .getCategoryFacets, .getDuplicateTags,
            .getFilteredCategoryFacets, .getOrphanTags, .getTagDate, .getTagItems,
            .getTagYearStrings, .renameCategoryTag, .resolveDuplicateTags, .searchTags,
            .searchItems
        ]
        if #available(iOS 26.0, macOS 26.0, *) {
            actions += [.inferItemForm, .generateMonthlySummary, .searchItemsByNaturalLanguage]
        }
        return actions
    }

    static var searchTags: Self {
        .init("search_tags", TagEntity.typeDisplayRepresentation.name, [.query], .read) { input in
            let tags = try input.tagQuery.entities(matching: input.string(.query))
            return .array(tags.map(IncomesMCPOutput.tag))
        }
    }

    static var searchItems: Self {
        .init("search_items", ItemEntity.typeDisplayRepresentation.name, [.query], .read) { input in
            let items = try input.itemQuery.entities(matching: input.string(.query))
            return .array(items.map(IncomesMCPOutput.item))
        }
    }
}
