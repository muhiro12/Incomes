import Foundation
import MCP

extension IncomesMCPInput {
    func review() throws -> String {
        var review = arguments
        if let file = review["file"]?.stringValue {
            review["file"] = .string("\(file.utf8.count) base64 bytes")
        }
        if arguments["item"] != nil {
            review["item"] = try IncomesMCPOutput.item(item)
        }
        if arguments["items"] != nil {
            review["items"] = try .array(items.map(IncomesMCPOutput.item))
        }
        if arguments["tag"] != nil {
            review["tag"] = try IncomesMCPOutput.tag(tag)
        }
        if arguments["ledger"] != nil {
            review["ledger"] = try IncomesMCPOutput.ledger(destination)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try String(bytes: encoder.encode(review), encoding: .utf8) ?? ""
    }
}
