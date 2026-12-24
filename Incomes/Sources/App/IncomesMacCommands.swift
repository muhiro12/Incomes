#if os(macOS)
import AppKit
import SwiftUI

struct IncomesMacCommands: Commands {
    @FocusedValue(MainNavigationRouter.self)
    private var router

    private var isAvailable: Bool {
        router != nil && router?.sheetRoute == nil && router?.fullScreenRoute == nil
    }

    private var availableRouter: MainNavigationRouter? {
        // Check for independent sheets at invocation. SwiftUI can refresh menus before dismissal finishes.
        guard isAvailable, let window = NSApp.keyWindow, !window.isSheet, window.attachedSheet == nil else {
            return nil
        }
        return router
    }

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings") {
                guard let target = availableRouter else {
                    return
                }
                target.settingsDestination = .root
                target.sheetRoute = .settings
            }
            .keyboardShortcut(",")
            .disabled(!isAvailable)
        }
    }
}
#endif
