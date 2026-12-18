import Foundation
import MCP

struct IncomesMCPAction {
    enum Access {
        case read
        case confirm
    }

    let name: String
    let title: LocalizedStringResource
    let fields: [IncomesMCPField]
    let access: Access
    let execute: @MainActor (IncomesMCPInput) async throws -> MCP.Value

    var tool: Tool {
        let properties = Dictionary(uniqueKeysWithValues: fields.map { ($0.name, MCP.Value.object($0.schema)) })
        let required = fields.filter(\.required).map { MCP.Value.string($0.name) }
        let suffix = access == .confirm ? ". Requires approval in Incomes." : ""
        return .init(
            name: name,
            description: String(localized: title) + suffix,
            inputSchema: [
                "type": "object",
                "properties": .object(properties),
                "required": .array(required),
                "additionalProperties": false
            ],
            annotations: access == .read ? [.readOnly] : [.destructive]
        )
    }

    init(
        _ name: String,
        _ title: LocalizedStringResource,
        _ fields: [IncomesMCPField],
        _ access: Access,
        execute: @escaping @MainActor (IncomesMCPInput) async throws -> MCP.Value
    ) {
        self.name = name
        self.title = title
        self.fields = fields
        self.access = access
        self.execute = execute
    }
}
