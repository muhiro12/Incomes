//
//  NotificationService+RouteDelivery.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2026/03/07.
//

import Foundation
import MHPlatform
import UserNotifications

extension NotificationService {
    var notificationLogger: MHLogger {
        routeLogger
    }

    func registerNotificationCategories() {
        MHNotificationOrchestrator.registerCategories(
            [
                .init(
                    identifier: UpcomingPaymentNotificationIdentifiers.categoryIdentifier,
                    actions: [
                        .init(
                            identifier: NotificationRoutePayload.viewItemActionIdentifier,
                            title: String(localized: "View Item")
                        ),
                        .init(
                            identifier: NotificationRoutePayload.viewMonthActionIdentifier,
                            title: String(localized: "View Month")
                        )
                    ]
                )
            ],
            center: UNUserNotificationCenter.current()
        )
    }

    func deliverNotificationRoute(
        from response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        let payload = NotificationRoutePayload.codec.decode(userInfo)
        let responseContext = MHNotificationResponseContext(
            actionIdentifier: response.actionIdentifier
        )
        let deliveredOutcome = await MHNotificationOrchestrator.deliverRouteURL(
            payload: payload,
            response: responseContext,
            destination: routeDestination,
            clearPendingURLWhenNoRoute: true
        )

        switch deliveredOutcome.source {
        case .payload:
            notificationLogger.info(
                "notification_route.resolved",
                metadata: IncomesLogging.metadata(
                    ("route_source", "payload")
                )
            )
        case .fallback:
            notificationLogger.warning(
                "notification_route.resolved",
                metadata: IncomesLogging.metadata(
                    ("route_source", "fallback")
                )
            )
        case .noRoute:
            notificationLogger.info(
                "notification_route.no_route",
                metadata: IncomesLogging.metadata(
                    ("route_source", "none")
                )
            )
        }
    }
}
