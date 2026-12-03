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

    init(name: String) {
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
        let yearlyItems = Dictionary(grouping: items) { $0.localDate.stringValueWithoutLocale(.yyyy) }
        let currentYearStrings = yearlyItems.keys.sorted(by: >)
        let firstYearString = currentYearStrings.first

        List {
            ForEach(currentYearStrings, id: \.self) { yearString in
                TagItemListSection(
                    items: yearlyItems[yearString] ?? [],
                    yearString: yearString,
                    showsItemDetailTip: yearString == firstYearString
                )
                if !isSubscribeOn {
                    AdvertisementSection(.media)
                }
            }
        }
        .listStyle(.grouped)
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
                router.selectedTag = target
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
