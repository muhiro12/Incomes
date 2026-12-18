//
//  ContentItemListView.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2025/07/09.
//

import MHPlatform
import SwiftData
import SwiftUI

struct ContentItemListView {
    @Environment(\.ledgerIdentifier)
    private var ledgerIdentifier

    @Environment(MainNavigationRouter.self)
    private var router
    @Query private var contentTags: [Tag]
    @State private var renameRequest: ContentRenameOperations.Review?

    @Environment(Tag.self)
    private var tag
    @Environment(IncomesTipController.self)
    private var tipController

    @AppStorage(\.isSubscribeOn)
    private var isSubscribeOn

    private let refineSearch: (() -> Void)?

    init(name: String, refineSearch: (() -> Void)? = nil) {
        self.refineSearch = refineSearch
        _contentTags = .init(.tags(.nameIs(name, type: .content)))
    }
}

extension ContentItemListView: View {
    var body: some View {
        let items = ContentRenameOperations.items(
            tags: contentTags,
            named: tag.name,
            ledgerIdentifier: ledgerIdentifier
        )
        Group {
            if let refineSearch {
                let sections = SearchResultOperations.sections(for: items)
                SearchResultContent(
                    sections: sections,
                    firstItemID: sections.first?.items.first?.persistentModelID,
                    refineSearch: refineSearch
                )
            } else {
                yearlyList(items)
            }
        }
        .navigationTitle(tag.displayName)
        .tagEntityIdentifier(tag)
        .task(id: items.count) {
            guard !items.isEmpty else {
                return
            }
            tipController.donateDidViewItemList()
        }
        .sheet(item: $renameRequest) { request in
            ContentRenameSheet(request: request) { target in
                if refineSearch != nil {
                    router.selectSearchPredicate(.tagIs(target))
                } else {
                    router.selectedTag = target
                }
            }
            .incomesSheetPresentation()
        }
        .toolbar {
            ToolbarItem {
                Button("Rename", systemImage: "pencil") {
                    renameRequest = .init(tag: tag, items: items, owner: ledgerIdentifier)
                }
                .disabled(items.isEmpty)
                .ledgerWriteAccess(owner: ledgerIdentifier)
            }
            ItemCountStatusToolbarItem(count: items.count)
        }
        .toolbar {
            CreateItemToolbarContent()
        }
    }

    private func yearlyList(_ items: [Item]) -> some View {
        let yearlyItems = Dictionary(grouping: items) { $0.localDate.stringValueWithoutLocale(.yyyy) }
        let years = yearlyItems.keys.sorted(by: >)
        return List {
            ForEach(years, id: \.self) { year in
                TagItemListSection(
                    items: yearlyItems[year] ?? [],
                    yearString: year,
                    showsItemDetailTip: year == years.first
                )
                if !isSubscribeOn {
                    AdvertisementSection(.media)
                }
            }
        }
        #if os(iOS)
        .listStyle(.grouped)
        #endif
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    @Previewable @Query var tags: [Tag]

    NavigationStack {
        if let tag = tags.first(where: { previewTag in
            previewTag.type == .content
        }) {
            ContentItemListView(name: tag.name)
                .environment(tag)
                .environment(MainNavigationRouter())
        }
    }
}
