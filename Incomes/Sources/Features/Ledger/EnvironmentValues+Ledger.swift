import SwiftData
import SwiftUI

extension EnvironmentValues {
    @Entry var ledgerIsAvailable = true
    @Entry var ledgerIdentifier = LedgerIdentifier.default
    @Entry var ledgerBalances: [PersistentIdentifier: Decimal] = [:]
    @Entry var selectedLedgerIdentifier: Binding<String>?
    @Entry var workspaceLedgers: [LedgerRecord] = []
}
