//
//  IncomesSampleData.swift
//
//
//  Created by Hiromu Nakano on 2024/06/17.
//

import SwiftData
import SwiftUI

/// Previews with the standard sample ledger in an in-memory store.
struct IncomesSampleData: PreviewModifier {
    typealias Context = IncomesPlatformEnvironment

    static func makeSharedContext() throws -> Context {
        try makePreviewContext(profile: .standard)
    }

    func body(content: Content, context: Context) -> some View {
        content
            .incomesPreviewPlatformEnvironment(context)
    }
}

extension IncomesSampleData {
    /// Creates a preview environment whose in-memory store holds `profile`.
    static func makePreviewContext(
        profile: SampleDataOperations.Profile
    ) throws -> Context {
        try makePreviewContext { context in
            try SampleDataOperations.seedAndSave(context: context, profile: profile)
        }.environment
    }

    /// Shares the isolated preview environment setup with capture scenarios.
    static func makePreviewContext<Fixture>(
        seed: (ModelContext) throws -> Fixture
    ) throws -> (environment: Context, fixture: Fixture) {
        let modelContainer = try IncomesPlatformEnvironmentFactory.makePreviewModelContainer()
        let logging = MainActor.assumeIsolated {
            IncomesLogging.makePreviewBootstrap()
        }
        let fixture = try seed(modelContainer.mainContext)
        let environment = MainActor.assumeIsolated {
            IncomesPlatformEnvironmentFactory.make(
                modelContainer: modelContainer,
                platformMode: .preview,
                logging: logging
            )
        }
        return (environment, fixture)
    }
}
