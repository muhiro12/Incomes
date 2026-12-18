import AppIntents
import Foundation
import MCP
import MHPlatform
import SwiftData

struct IncomesMCPInput {
    struct Services {
        let context: ModelContext
        let notificationService: NotificationService
        let logging: MHLoggingBootstrap
        let inbox: IncomesRouteInbox
    }

    static let invalid = MCPError.invalidParams("Check the arguments and use IDs returned by this app.")
    private static let amountPattern = #"^-?[0-9]{1,20}(\.[0-9]{1,16})?$"#

    let services: Services
    let access: IncomesLocalMCPAccess
    private(set) var reviewedScope: ItemEditScopeReview?
    let arguments: [String: MCP.Value]

    var context: ModelContext {
        services.context
    }

    // App Intents assigns dependencies only during system execution. Never mutate a shared default query.
    var itemQuery: ItemEntityQuery {
        let query = ItemEntityQuery()
        query.modelContainer = context.container
        return query
    }

    var tagQuery: TagEntityQuery {
        let query = TagEntityQuery()
        query.modelContainer = context.container
        return query
    }

    var date: Date {
        get throws {
            let text = try string(.date)
            let formatter = Self.dateFormatter()
            guard let date = formatter.date(from: text), formatter.string(from: date) == text else {
                throw Self.invalid
            }
            return date
        }
    }

    var ledger: LedgerEntity? {
        get throws {
            guard arguments["ledger"] != nil else {
                return nil
            }
            return try destination
        }
    }

    var destination: LedgerEntity {
        get throws {
            let identifier = try string(.destination)
            guard let entity = try LedgerIntentSupport.entities(context: context).first(where: { entity in
                entity.id == identifier
            }) else {
                throw Self.invalid
            }
            return entity
        }
    }

    var item: ItemEntity {
        get throws {
            let identifier = try string(.item)
            guard let entity = try itemQuery.entities(for: [identifier]).first,
                  entity.id == identifier else {
                throw Self.invalid
            }
            return entity
        }
    }

    var items: [ItemEntity] {
        get throws {
            let identifiers = arguments["items"]?.arrayValue?.compactMap(\.stringValue) ?? []
            let entities = try itemQuery.entities(for: identifiers)
            guard !identifiers.isEmpty, identifiers.count == entities.count,
                  Set(entities.map(\.id)) == Set(identifiers) else {
                throw Self.invalid
            }
            return entities
        }
    }

    var tag: TagEntity {
        get throws {
            let identifier = try string(.tag)
            guard let entity = try tagQuery.entities(for: [identifier]).first,
                  entity.id == identifier else {
                throw Self.invalid
            }
            return entity
        }
    }

    var file: IntentFile {
        get throws {
            guard let data = try Data(base64Encoded: string(.file)) else {
                throw Self.invalid
            }
            return .init(data: data, filename: "import.incomes", type: .incomesData)
        }
    }

    var route: IncomesRoute {
        get throws {
            guard let url = try URL(string: string(.url)), let route = IncomesDeepLinkCodec.shared.parse(url) else {
                throw Self.invalid
            }
            return route
        }
    }

    init(
        services: Services,
        access: IncomesLocalMCPAccess,
        fields: [IncomesMCPField],
        arguments: [String: MCP.Value]
    ) throws {
        self.services = services
        self.access = access
        guard Set(arguments.keys).isSubset(of: fields.map(\.name)) else {
            throw Self.invalid
        }
        var resolved = arguments
        for field in fields {
            if let value = arguments[field.name] ?? field.schema["default"] {
                guard field.accepts(value) else {
                    throw Self.invalid
                }
                resolved[field.name] = value
            } else if field.required {
                throw Self.invalid
            }
        }
        self.arguments = resolved
        if resolved["scope"] != nil {
            let value: ItemMutationScopeIntentValue = try choice(.scope)
            reviewedScope = try ItemEditScopeReview(context: context, item: item.model(in: context), scope: value.scope)
        }
    }

    static func dateFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = .init(identifier: "en_US_POSIX")
        formatter.calendar = .init(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    func string(_ field: IncomesMCPField) throws -> String {
        guard let value = arguments[field.name]?.stringValue else {
            throw Self.invalid
        }
        return value
    }

    func integer(_ field: IncomesMCPField) throws -> Int {
        guard let value = arguments[field.name]?.intValue else {
            throw Self.invalid
        }
        return value
    }

    func boolean(_ field: IncomesMCPField) throws -> Bool {
        guard let value = arguments[field.name]?.boolValue else {
            throw Self.invalid
        }
        return value
    }

    func amount(_ field: IncomesMCPField) throws -> IntentCurrencyAmount {
        let text = try string(field)
        guard text.range(of: Self.amountPattern, options: .regularExpression) != nil,
              let amount = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
            throw Self.invalid
        }
        return ItemIntentCurrencySupport.amount(from: amount)
    }

    func choice<T: RawRepresentable>(_ field: IncomesMCPField) throws -> T where T.RawValue == String {
        guard let value = try T(rawValue: string(field)) else {
            throw Self.invalid
        }
        return value
    }
}
