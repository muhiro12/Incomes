import SwiftData
import SwiftUI

struct WatchTagItemListView: View {
    let tag: Tag

    var items: [Item] {
        TagQueryOperations.items(for: tag)
    }

    var body: some View {
        List {
            Section {
                if !items.isEmpty {
                    ForEach(items) { item in
                        WatchItemRow(item: item)
                    }
                } else {
                    Text("No items")
                }
            } header: {
                Text(tag.displayName)
                    .textCase(nil)
            }
        }
        .navigationTitle("Items")
    }
}
