import Foundation
import MCP

extension IncomesMCPInput {
    private static func record(_ record: ItemBalanceProjectionReview.RecordSignature) throws -> MCP.Value {
        let formatter = dateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: .zero)
        return [
            "id": .string(try PersistentIdentifierCoder.encode(record.itemID)),
            "date": .string(formatter.string(from: record.utcDate)),
            "content": .string(record.content),
            "category": .string(record.category),
            "priority": .int(record.priority),
            "income": .string(record.income.description),
            "outgo": .string(record.outgo.description)
        ]
    }

    func review() throws -> String {
        var review = arguments
        if let file = review["file"]?.stringValue {
            review["file"] = .string("\(file.utf8.count) base64 bytes")
        }
        if arguments["item"] != nil {
            let selected = try item
            review["item"] = IncomesMCPOutput.item(selected)
            if let reviewedScope, reviewedScope.scope != .thisItem {
                review["series"] = try .array(reviewedScope.records.map(Self.record))
            }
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
