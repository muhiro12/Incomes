import SwiftUI

struct MainNavigationYearPicker: View {
    let yearTags: [Tag]
    let selectedYearTag: Tag?

    @Binding var selection: Tag.ID?

    let onNavigate: (IncomesRoute) -> Void
    let onDelete: (Tag) -> Void

    var body: some View {
        Menu {
            Picker("Year", selection: $selection) {
                if selection == nil {
                    Text("Select a Year")
                        .tag(Tag.ID?.none)
                }
                ForEach(yearTags, id: \.persistentModelID) { yearTag in
                    Text(yearTag.displayName)
                        .tag(Optional(yearTag.persistentModelID))
                }
            }
            .pickerStyle(.inline)

            if let selectedYearTag {
                Divider()
                MainNavigationYearContextMenu(
                    onNavigate: onNavigate,
                    onDelete: onDelete
                )
                .environment(selectedYearTag)
            }
        } label: {
            HStack {
                if let selectedYearTag {
                    Text(selectedYearTag.displayName)
                        .font(.headline)
                } else {
                    Text("Select a Year")
                }
                Image(systemName: "chevron.down")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.primary)
        }
        .menuIndicator(.hidden)
    }
}
