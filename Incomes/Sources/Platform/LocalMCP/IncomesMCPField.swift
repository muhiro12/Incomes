import MCP

struct IncomesMCPField {
    private static let maximumCount = 60
    private static let defaultRange = 10
    private static let maximumRange = 50
    private static let maximumPriority = 10
    private static let lastYear = 9_999
    private static let minimumGroupSize = 3

    static let date = string("date", "Local calendar day, YYYY-MM-DD")
    static let content = string("content")
    static let income = string("income", "Decimal string in the current currency")
    static let outgo = string("outgo", "Decimal string in the current currency")
    static let category = string("category")
    static let name = string("name")
    static let newName = string("newName")
    static let repeatID = string("repeatID")
    static let repeatMonths = string("repeatMonths", "Comma-separated YYYY-MM months", fallback: "")
    static let text = string("text")
    static let query = string("query")
    static let request = string("request")
    static let url = string("url", "An Incomes deep link")
    static let ledger = string("ledger", "ID from get_ledgers, defaults to the default ledger", optional: true)
    static let destination = string("ledger", "ID from get_ledgers")
    static let item = string("item", "Item ID from an item query")
    static let items = Self("items", schema: ["type": "array", "items": ["type": "string"], "minItems": 1])
    static let tag = string("tag", "ID from search_tags")
    static let file = string("file", "Base64-encoded Incomes file contents")
    static let scope = Self("scope", schema: [
        "type": "string", "enum": ["thisItem", "futureItems", "allItems"], "default": "thisItem"
    ])
    static let policy = Self("policy", schema: ["type": "string", "enum": ["merge", "replace"], "default": "merge"])
    static let priority = integer("priority", 0...maximumPriority, fallback: 0)
    static let repeatCount = integer("repeatCount", 1...maximumCount, fallback: 1)
    static let minimumGroupCount = integer("minimumGroupCount", 1...maximumCount, fallback: minimumGroupSize)
    static let minimumRepeatItemCount = integer("minimumRepeatItemCount", 1...maximumCount, fallback: minimumGroupSize)
    static let range = integer("range", 1...maximumRange, fallback: defaultRange)
    static let sourceYear = integer("sourceYear", 1...lastYear)
    static let targetYear = integer("targetYear", 1...lastYear)
    static let currentYear = integer("currentYear", 1...lastYear, optional: true)
    static let includeSingleItems = boolean("includeSingleItems", false)
    static let skipExistingItems = boolean("skipExistingItems", true)
    static let recalculatesBalances = boolean("recalculatesBalances", false)
    static let adoptsFileCurrency = boolean("adoptsFileCurrency", false)

    let name: String
    let schema: [String: MCP.Value]
    let required: Bool

    private init(_ name: String, schema: [String: MCP.Value], optional: Bool = false) {
        self.name = name
        self.schema = schema
        required = !optional && schema["default"] == nil
    }

    private static func string(
        _ name: String,
        _ description: String? = nil,
        fallback: String? = nil,
        optional: Bool = false
    ) -> Self {
        var schema: [String: MCP.Value] = ["type": "string"]
        schema["description"] = description.map(MCP.Value.string)
        schema["default"] = fallback.map(MCP.Value.string)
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
        case ("array", .array(let list)):
            !list.isEmpty && list.allSatisfy { $0.stringValue != nil }
        default:
            false
        }
    }
}
