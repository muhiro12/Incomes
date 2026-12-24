import AppIntents
import CryptoKit
import Foundation
import MCP

enum IncomesMCPOutput {
    static func date(_ date: Date) -> MCP.Value {
        .string(IncomesMCPInput.dateFormatter().string(from: date))
    }

    static func item(_ item: ItemEntity) -> MCP.Value {
        var fields: [String: MCP.Value] = [
            "id": .string(item.id),
            "date": date(item.date),
            "content": .string(item.content),
            "income": .string(item.income.description),
            "outgo": .string(item.outgo.description),
            "netIncome": .string(item.netIncome.description),
            "category": item.category.map(MCP.Value.string) ?? .null,
            "priority": .int(item.priority),
            "repeatID": .string(item.repeatID.uuidString),
            "ledger": .string(item.ledgerIdentifier.rawValue)
        ]
        if let revision = revision(of: fields) {
            fields["revision"] = .string(revision)
        }
        return .object(fields)
    }

    // A comparison token for the values a client read, never an access credential.
    private static func revision(of fields: [String: MCP.Value]) -> String? {
        var snapshot = fields
        snapshot["currency"] = .string(IncomesCurrencyPreference.fileCurrency().effectiveCode)
        guard let text = try? encode(.object(snapshot)) else {
            return nil
        }
        return Data(SHA256.hash(data: Data(text.utf8))).base64EncodedString()
    }

    static func ledger(_ ledger: LedgerEntity) -> MCP.Value {
        ["id": .string(ledger.id), "name": .string(ledger.name)]
    }

    static func tag(_ tag: TagEntity) -> MCP.Value {
        [
            "id": .string(tag.id),
            "name": .string(tag.name),
            "typeID": .string(tag.typeID),
            "displayName": .string(tag.displayName)
        ]
    }

    static func amount(_ value: IntentCurrencyAmount) -> MCP.Value {
        let code = value.currencyCode.isEmpty
            ? IncomesCurrencyPreference.fileCurrency().effectiveCode
            : value.currencyCode
        return ["amount": .string(value.amount.description), "currencyCode": .string(code)]
    }

    static func encode(_ value: MCP.Value) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let text = try String(bytes: encoder.encode(value), encoding: .utf8) else {
            throw MCPError.internalError("Encoding failed.")
        }
        return text
    }
}
