//
//  SpacerToolbarItem.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2025/05/07.
//

import SwiftUI

struct SpacerToolbarItem: ToolbarContent {
    private let placement: ToolbarItemPlacement

    init(placement: ToolbarItemPlacement = .automatic) {
        self.placement = placement
    }
}

extension SpacerToolbarItem {
    @ToolbarContentBuilder var body: some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            ToolbarSpacer(placement: placement)
        } else {
            ToolbarItem(placement: placement) {
                Button(action: {
                    // no-op
                }, label: {
                    Label("", systemImage: "")
                })
                .accessibilityHidden(true)
                .disabled(true)
                .allowsHitTesting(false)
            }
        }
    }
}

#Preview {
    NavigationStack {
        Text("Toolbar Spacer Preview")
    }
    .toolbar {
        SpacerToolbarItem(placement: .automatic)
        ToolbarItem(placement: .automatic) {
            Button(action: {
                // no-op
            }, label: {
                Label(.init("Action"), systemImage: "plus")
            })
        }
    }
}
