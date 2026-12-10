//
//  RemoteConfigurationService.swift
//
//
//  Created by Hiromu Nakano on 2024/06/06.
//

import Foundation
import MHPlatform

@Observable
final class RemoteConfigurationService {
    private(set) var isLoading = false

    let announcements: IncomesAnnouncements
    let scheduledUpdates: RemoteUpdateOperations

    private let logger: MHLogger

    init(
        logger: MHLogger,
        scheduledUpdates: RemoteUpdateOperations,
        announcements: IncomesAnnouncements
    ) {
        self.logger = logger
        self.scheduledUpdates = scheduledUpdates
        self.announcements = announcements
    }

    func visibleAnnouncements(at date: Date) -> [MHAnnouncement] {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        return announcements.store.visibleAnnouncements(
            installedVersion: version.flatMap(MHAppVersion.init),
            at: date,
            appLanguage: Bundle.main.preferredLocalizations.first,
            preferredLanguages: Locale.preferredLanguages
        )
    }

    func load() async throws {
        guard scheduledUpdates.isEnabled, isLoading == false else {
            return
        }
        isLoading = true
        defer {
            isLoading = false
        }
        try await prepareScheduledUpdates()
    }

    private func prepareScheduledUpdates() async throws {
        do {
            guard let preparation = try await scheduledUpdates.prepare() else {
                return
            }
            let evaluation = preparation.evaluation
            logger.notice(
                "remote_update.prepared",
                metadata: IncomesLogging.metadata(
                    ("decision", String(describing: evaluation.decision)),
                    ("reason", evaluation.reason.rawValue),
                    ("revision", IncomesLogging.optionalInt(evaluation.revision)),
                    ("minimum_version", evaluation.minimumVersion?.description),
                    ("policy_freshness", evaluation.policyFreshness.rawValue),
                    ("publication_freshness", evaluation.publicationFreshness.rawValue)
                )
            )
            for error in [preparation.restorationError, preparation.refreshError].compactMap(\.self) {
                logger.error("remote_update.preparation_failed", metadata: IncomesLogging.errorMetadata(error))
            }
        } catch {
            logger.error("remote_update.preparation_failed", metadata: IncomesLogging.errorMetadata(error))
            throw error
        }
    }
}
