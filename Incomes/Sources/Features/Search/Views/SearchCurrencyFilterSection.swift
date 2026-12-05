import SwiftUI

struct SearchCurrencyFilterSection: View {
    @Binding var minValue: String
    @Binding var maxValue: String
    let isMinimumValueValid: Bool
    let isMaximumValueValid: Bool
    let controlSpacing: CGFloat
    let applySearch: () -> Void

    var body: some View {
        Section {
            SearchCurrencyFilterFields(
                minValue: $minValue,
                maxValue: $maxValue,
                isMinimumValueValid: isMinimumValueValid,
                isMaximumValueValid: isMaximumValueValid,
                controlSpacing: controlSpacing,
                applySearch: applySearch
            )
        } header: {
            Text("Filter")
        } footer: {
            if !isFilterValid {
                SearchCurrencyFilterValidationMessage()
            }
        }
    }
}

private extension SearchCurrencyFilterSection {
    var isFilterValid: Bool {
        isMinimumValueValid && isMaximumValueValid
    }
}
