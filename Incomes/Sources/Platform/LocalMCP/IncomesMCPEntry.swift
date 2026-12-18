#if os(macOS)
import Foundation
import SwiftUI

@main
enum IncomesMCPEntry {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments.dropFirst()
        guard !arguments.contains("--incomes-local-mcp-probe") else {
            exit(EXIT_FAILURE)
        }
        if arguments.first == "--mcp" {
            IncomesMCPSocket.relay()
        }
        IncomesApp.main()
    }
}
#endif
