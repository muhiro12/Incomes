//
//  RepeatCountPicker.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2024/06/03.
//

import SwiftUI

struct RepeatCountPicker {
    private enum Constants {
        static let wheelSize: CGFloat = 80
    }

    @Binding private var selection: Int

    init(selection: Binding<Int>) {
        self._selection = selection
    }
}

extension RepeatCountPicker: View {
    var body: some View {
        HStack {
            Text("Repeat")
            Spacer()
            Picker(selection: $selection) {
                ForEach(ItemCreationOperations.repeatCountRange, id: \.self) { count in
                    Text(count, format: .number)
                }
            } label: {
                Text("Repeat")
            }
            #if os(iOS)
            .pickerStyle(WheelPickerStyle())
            .labelsHidden()
            .frame(
                width: Constants.wheelSize,
                height: Constants.wheelSize
            )
            .clipped()
            #else
            .labelsHidden()
            #endif
        }
    }
}

#Preview {
    RepeatCountPicker(selection: .constant(ItemCreationOperations.defaultRepeatCount))
}
