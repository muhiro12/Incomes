//
//  AdvertisementSection.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2022/01/17.
//

import MHPlatform
import SwiftUI

struct AdvertisementSection: View {
    private static let houseAdInterval = 10

    @Environment(MHAppRuntime.self)
    private var appRuntime
    @AppStorage(\.isSubscribeOn)
    private var isSubscribeOn

    private let layout: MHNativeAdLayout
    private let promotion: HouseAd?

    #if os(iOS)
    @State private var prefersHouseAd = Int.random(in: 0..<Self.houseAdInterval) == 0
    @State private var requestFailed = false
    #endif

    var body: some View {
        if !isSubscribeOn, appRuntime.premiumStatus == .inactive {
            #if os(iOS)
            if appRuntime.canDisplayAds,
               let unit = appRuntime.configuration.nativeAdUnitID,
               !requestFailed, !(prefersHouseAd && promotion != nil) {
                NativeAdvertisementSection(unit: unit, layout: layout) {
                    requestFailed = true
                }
            } else if appRuntime.adsConsentStatus != .pending {
                houseSection
            }
            #else
            houseSection
            #endif
        }
    }

    @ViewBuilder private var houseSection: some View {
        if let promotion {
            Section {
                HouseAdView(offer: promotion)
            }
        }
    }

    init(_ layout: MHNativeAdLayout, promotion: HouseAd? = nil) {
        self.layout = layout
        self.promotion = promotion
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    List {
        AdvertisementSection(.media, promotion: .cookle)
        AdvertisementSection(.compact, promotion: .incomes)
    }
}

#Preview("Ads unavailable") {
    List {
        Text(verbatim: "Content before ads")
        AdvertisementSection(.media)
        AdvertisementSection(.compact)
        Text(verbatim: "Content after ads")
    }
    .environment(MHAppRuntime(runtimeOnly: .init()))
}
