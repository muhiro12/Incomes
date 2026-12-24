import MCP

struct IncomesMCPField {
    private static let maximumCount = 60
    private static let defaultRange = 10
    private static let maximumRange = 50
    private static let lastYear = 9_999
    private static let minimumGroupSize = 3

    static let item = string("item", "Exact item ID from this store")
    static let revision = string("revision", "Revision returned with this item. Read it again if it changed.")
    static let priority = integer("priority", ItemFormInput.priorityRange, optional: true)
    static let date = string("date", "Local calendar day, YYYY-MM-DD")
    static let content = string("content")
    static let income = string("income", "Decimal string in the current currency")
    static let outgo = string("outgo", "Decimal string in the current currency")
    static let category = string("category")
    static let name = string("name")
    static let repeatID = string("repeatID")
    static let query = string("query")
    static let ledger = string("ledger", "ID from get_ledgers, defaults to the default ledger", optional: true)
    static let destination = string("ledger", "ID from get_ledgers")
    static let tag = string("tag", "ID from a tag query")
    static let file = string("file", "Base64-encoded Incomes file contents")
    static let policy = Self("policy", schema: ["type": "string", "enum": ["merge", "replace"], "default": "merge"])
    static let repeatCount = integer("repeatCount", 1...maximumCount, fallback: 1)
    static let minimumGroupCount = integer("minimumGroupCount", 1...maximumCount, fallback: minimumGroupSize)
    static let minimumRepeatItemCount = integer("minimumRepeatItemCount", 1...maximumCount, fallback: minimumGroupSize)
    static let range = integer("range", 1...maximumRange, fallback: defaultRange)
    static let currentYear = integer("currentYear", 1...lastYear, optional: true)
    static let includeSingleItems = boolean("includeSingleItems", false)
    static let skipExistingItems = boolean("skipExistingItems", true)

    let name: String
    let schema: [String: MCP.Value]
    let required: Bool

    var optional: Self {
        Self(name, schema: schema, optional: true)
    }

    private init(_ name: String, schema: [String: MCP.Value], optional: Bool = false) {
        self.name = name
        self.schema = schema
        required = !optional && schema["default"] == nil
    }

    private static func string(
        _ name: String,
        _ description: String? = nil,
        optional: Bool = false
    ) -> Self {
        var schema: [String: MCP.Value] = ["type": "string"]
        schema["description"] = description.map(MCP.Value.string)
        return .init(name, schema: schema, optional: optional)
    }

    private static func integer(
        _ name: String,
        _ range: ClosedRange<Int>,
        fallback: Int? = nil,
        optional: Bool = false
    ) -> Self {
        var schema: [String: MCP.Value] = [
            "type": "integer", "minimum": .int(range.lowerBound), "maximum": .int(range.upperBound)
        ]
        schema["default"] = fallback.map(MCP.Value.int)
        return .init(name, schema: schema, optional: optional)
    }

    private static func boolean(_ name: String, _ fallback: Bool) -> Self {
        .init(name, schema: ["type": "boolean", "default": .bool(fallback)])
    }

    func accepts(_ value: MCP.Value) -> Bool {
        switch (schema["type"]?.stringValue, value) {
        case ("string", .string):
            schema["enum"]?.arrayValue?.contains(value) ?? true
        case ("integer", .int(let number)):
            number >= (schema["minimum"]?.intValue ?? .min) && number <= (schema["maximum"]?.intValue ?? .max)
        case ("boolean", .bool):
            true
        default:
            false
        }
    }
}
