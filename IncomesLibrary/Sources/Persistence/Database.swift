//
//  Database.swift
//  IncomesLibrary
//
//  Created by Hiromu Nakano on 2025/09/10.
//

import Foundation

/// Shared database file locations used by the app and extensions.
public enum Database {
    /// The host and its widgets always select the same store for their build.
    public static let url = storeURL(in: AppGroup.containerURL)

    static let legacyURL = URL.applicationSupportDirectory.appendingPathComponent(fileName)
    static let fileName = "Incomes.sqlite"

    static func storeURL(in directory: URL) -> URL {
        #if DEBUG
        directory.appendingPathComponent("Incomes-Development.sqlite")
        #else
        directory.appendingPathComponent(fileName)
        #endif
    }
}
