//
//  IncomesMonetizationConfiguration.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2026/04/14.
//

import Foundation
import MHPlatform
#if DEBUG
import MHAppRuntimeAds
import MHAppRuntimeLicenses
import SwiftUI
#endif

enum IncomesMonetizationConfiguration {
    #if DEBUG
    static let subscriptionProductIDs: [String] = []
    #else
    static let subscriptionProductIDs = ["com.muhiro12.Incomes.subscriptions.monthly"]
    #endif

    static let nativeAdUnitID = "ca-app-pub-2619807738023307/6289245055"
    static let nativeAdUnitIDDev = "ca-app-pub-3940256099942544/3986624511"

    /// Keeps regional consent verification out of distribution builds.
    static var adsConsent: MHAdsConsentConfiguration {
        #if DEBUG
        .init(
            debugGeography: ProcessInfo.processInfo
                .environment["INCOMES_ADS_CONSENT_DEBUG_GEOGRAPHY"]
                .flatMap(MHAdsConsentConfiguration.DebugGeography.init(rawValue:))
        )
        #else
        .init()
        #endif
    }

    @MainActor
    static func makeRuntime(configuration: MHAppConfiguration) -> MHAppRuntime {
        #if DEBUG
        let ads = MHAppRuntimeAdsBundle(configuration: configuration)
        let licenses = MHAppRuntimeLicensesBundle(configuration: configuration)
        return .init(
            configuration: configuration,
            preferenceStore: .init(),
            startStore: { receive in receive([]) },
            subscriptionSectionFactory: .init {
                Text(verbatim: "StoreKit is disabled in Incomes Debug.")
            },
            startAds: ads.startAds,
            nativeAdFactory: ads.nativeAdFactory,
            licensesFactory: licenses.licensesFactory,
            adsConsent: ads.adsConsent
        )
        #else
        .init(configuration: configuration)
        #endif
    }
}
