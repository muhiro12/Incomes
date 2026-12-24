//
//  WideListItem.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2020/04/10.
//

import SwiftData
import SwiftUI

struct WideListItem: View {
    private enum Constants {
        static let balanceColumnWidth: CGFloat = 120
        static let dateColumnWidth: CGFloat = 64
        static let incomeColumnWidth: CGFloat = 80
        static let outgoColumnWidth: CGFloat = 80
    }

    @Environment(\.ledgerBalances)
    private var ledgerBalances

    @Environment(Item.self)
    private var item

    var body: some View {
        let amounts = ItemSummaryOperations.itemAmountColumns(
            income: item.income,
            outgo: item.outgo
        )

        HStack {
            Text(item.localDate, format: .dateTime.month().day())
                .font(.subheadline)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: Constants.dateColumnWidth)
            Divider()
            TitleListItem()
            Divider()
            HStack {
                Text(amounts.income?.asCurrency ?? "")
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: Constants.incomeColumnWidth, alignment: .trailing)
                Divider()
                Text(amounts.outgo?.asMinusCurrency ?? "")
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: Constants.outgoColumnWidth, alignment: .trailing)
            }
            .font(IncomesLedgerLayout.amountFont)
            .lineLimit(1)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            Divider()
            Text((ledgerBalances[item.persistentModelID]?.asCurrency ?? ItemSummaryOperations.unavailableAmountText))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .monospacedDigit()
                .frame(minWidth: Constants.balanceColumnWidth, alignment: .trailing)
                .foregroundStyle((ledgerBalances[item.persistentModelID] ?? .zero) < .zero ? Color.red : Color.primary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview(traits: .landscapeRight, .modifier(IncomesSampleData())) {
    @Previewable @Query var items: [Item]

    List {
        WideListItem()
            .environment(items[0])
        WideListItem()
            .environment(items[1])
    }
}
