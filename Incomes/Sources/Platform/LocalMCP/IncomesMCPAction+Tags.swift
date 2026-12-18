import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var deleteOrphanTags: Self {
        .init(
            "delete_orphan_tags",
            DeleteOrphanTagsIntent.title,
            [],
            .confirm
        ) { input in
            let intent = DeleteOrphanTagsIntent()
            intent.modelContainer = input.context.container
            intent.logging = input.services.logging
            let result = try await intent.perform()
            let value = result.value
            return value.map(MCP.Value.int) ?? .null
        }
    }

    static var getCategoryFacets: Self {
        .init(
            "get_category_facets",
            GetCategoryFacetsIntent.title,
            [],
            .read
        ) { input in
            let intent = GetCategoryFacetsIntent()
            intent.modelContainer = input.context.container
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(MCP.Value.string))
        }
    }

    static var getDuplicateTags: Self {
        .init(
            "get_duplicate_tags",
            GetDuplicateTagsIntent.title,
            [],
            .read
        ) { input in
            let intent = GetDuplicateTagsIntent()
            intent.modelContainer = input.context.container
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.tag))
        }
    }

    static var getFilteredCategoryFacets: Self {
        .init(
            "get_filtered_category_facets",
            GetFilteredCategoryFacetsIntent.title,
            [.query],
            .read
        ) { input in
            let intent = GetFilteredCategoryFacetsIntent()
            intent.modelContainer = input.context.container
            intent.query = try input.string(.query)
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(MCP.Value.string))
        }
    }

    static var getOrphanTags: Self {
        .init(
            "get_orphan_tags",
            GetOrphanTagsIntent.title,
            [],
            .read
        ) { input in
            let intent = GetOrphanTagsIntent()
            intent.modelContainer = input.context.container
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.tag))
        }
    }

    static var getTagDate: Self {
        .init(
            "get_tag_date",
            GetTagDateIntent.title,
            [.tag],
            .read
        ) { input in
            let intent = GetTagDateIntent()
            intent.modelContainer = input.context.container
            intent.tag = try input.tag
            let result = try intent.perform()
            let value: Date? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.date) ?? .null
        }
    }

    static var getTagItems: Self {
        .init(
            "get_tag_items",
            GetTagItemsIntent.title,
            [.tag, .ledger],
            .read
        ) { input in
            let intent = GetTagItemsIntent()
            intent.modelContainer = input.context.container
            intent.tag = try input.tag
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var getTagYearStrings: Self {
        .init(
            "get_tag_year_strings",
            GetTagYearStringsIntent.title,
            [.tag, .ledger],
            .read
        ) { input in
            let intent = GetTagYearStringsIntent()
            intent.modelContainer = input.context.container
            intent.tag = try input.tag
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(MCP.Value.string))
        }
    }

    static var renameCategoryTag: Self {
        .init(
            "rename_category_tag",
            RenameCategoryTagIntent.title,
            [.tag, .newName],
            .confirm
        ) { input in
            let intent = RenameCategoryTagIntent()
            intent.modelContainer = input.context.container
            intent.tag = try input.tag
            intent.newName = try input.string(.newName)
            let result = try await intent.perform()
            let value = result.value
            return value.map(IncomesMCPOutput.tag) ?? .null
        }
    }

    static var resolveDuplicateTags: Self {
        .init(
            "resolve_duplicate_tags",
            ResolveDuplicateTagsIntent.title,
            [],
            .confirm
        ) { input in
            let intent = ResolveDuplicateTagsIntent()
            intent.modelContainer = input.context.container
            intent.logging = input.services.logging
            let result = try await intent.perform()
            let value = result.value
            return value.map(MCP.Value.int) ?? .null
        }
    }
}
