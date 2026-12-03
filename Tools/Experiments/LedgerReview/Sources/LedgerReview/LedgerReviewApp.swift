import SwiftUI

@main
struct LedgerReviewApp: App {
    private enum WindowSize {
        static let minimumWidth: CGFloat = 620
        static let minimumHeight: CGFloat = 520
        static let width: CGFloat = 800
        static let height: CGFloat = 660
    }

    private let ledger = Result { try ReviewLedger.load() }

    var body: some Scene {
        WindowGroup("帳簿の振り返り") {
            switch ledger {
            case .success(let ledger):
                ReviewWorkspace(ledger: ledger)
                    #if os(macOS)
                    .frame(minWidth: WindowSize.minimumWidth, minHeight: WindowSize.minimumHeight)
                #endif
            case .failure(let error):
                Text(error.localizedDescription)
            }
        }
        #if os(macOS)
        .defaultSize(width: WindowSize.width, height: WindowSize.height)
        #endif
    }
}
