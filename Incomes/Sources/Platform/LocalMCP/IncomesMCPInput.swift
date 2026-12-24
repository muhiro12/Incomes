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
    let arguments: [String: MCP.Value]

    var context: ModelContext {
        services.context
    }

    // App Intents assigns dependencies only during system execution. Never mutate a shared default query.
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

    var currentItem: ItemEntity {
        get throws {
            let identifier = try string(.item)
            guard let model = try ItemQueryOperations.item(context: context, encodedIdentifier: identifier) else {
                throw Self.invalid
            }
            let entity = try ItemEntity.make(from: model)
            guard entity.id == identifier,
                  case .object(let fields) = IncomesMCPOutput.item(entity),
                  fields["revision"]?.stringValue == (try string(.revision)) else {
                throw MCPError.invalidParams("Item changed. Read it again before editing.")
            }
            return entity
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
