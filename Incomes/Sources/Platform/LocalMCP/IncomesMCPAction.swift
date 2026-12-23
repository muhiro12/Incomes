import AppIntents
import Foundation
import MCP

struct IncomesMCPAction {
    enum Access {
        case read
        case nonDestructive
        case change

        var annotations: Tool.Annotations {
            switch self {
            case .read:
                [.readOnly]
            case .nonDestructive:
                [.readOnly(false), .nonDestructive]
            case .change:
                [.readOnly(false), .destructive]
            }
        }
    }

    let isDiscoverable: Bool
    let name: String
    let title: LocalizedStringResource
    let detail: String?
    let fields: [IncomesMCPField]
    let access: Access
    let execute: @MainActor (IncomesMCPInput) async throws -> MCP.Value

    var tool: Tool {
        let properties = Dictionary(uniqueKeysWithValues: fields.map { ($0.name, MCP.Value.object($0.schema)) })
        let required = fields.filter(\.required).map { MCP.Value.string($0.name) }
        return .init(
            name: name,
            description: [String(localized: title), detail].compactMap(\.self).joined(separator: ". "),
            inputSchema: [
                "type": "object",
                "properties": .object(properties),
                "required": .array(required),
                "additionalProperties": false
            ],
            annotations: access.annotations
        )
    }

    init<Intent: AppIntent>(
        _ name: String,
        _ intent: Intent.Type,
        _ fields: [IncomesMCPField],
        _ access: Access,
        detail: String? = nil,
        execute: @escaping @MainActor (IncomesMCPInput) async throws -> MCP.Value
    ) {
        self.name = name
        self.detail = detail
        isDiscoverable = intent.isDiscoverable
        title = intent.title
        self.fields = fields
        self.access = access
        self.execute = execute
    }
}
