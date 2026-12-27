//
//  AppGroup.swift
//  IncomesLibrary
//
//  Created by Hiromu Nakano on 2025/09/10.
//

import Foundation

/// Shared App Group identifiers and resolved container locations.
public enum AppGroup {
    #if DEBUG
    /// Shared only by development builds.
    public static let id = "group.com.muhiro12.Incomes.Debug"
    #else
    /// Shared by the released app and its extensions.
    public static let id = "group.com.muhiro12.Incomes"
    #endif

    /// Root container URL for the shared App Group.
    public static let containerURL: URL = {
        guard let url = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: id
        ) else {
            preconditionFailure(
                "Failed to resolve App Group container URL. Verify the app is signed with the App Group entitlement."
            )
        }
        return url
    }()
}
