// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package( // swiftlint:disable:this prefixed_toplevel_constant
    name: "IncomesLibrary",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .watchOS(.v11)
    ],
    products: [
        .library(
            name: "IncomesLibrary",
            targets: ["IncomesLibrary"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/muhiro12/MHPlatform",
            "1.25.0"..<"2.0.0"
        )
    ],
    targets: [
        .target(
            name: "IncomesLibrary",
            dependencies: [
                .product(
                    name: "MHFilePackage",
                    package: "MHPlatform"
                ),
                .product(
                    name: "MHPlatformCore",
                    package: "MHPlatform"
                )
            ],
            path: ".",
            sources: [
                "Sources"
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "IncomesLibraryTests",
            dependencies: ["IncomesLibrary"],
            path: "Tests/Default",
            resources: [
                .copy("Fixtures")
            ]
        ),
        .testTarget(
            name: "IncomesLibraryTimeZoneTests",
            dependencies: ["IncomesLibrary"],
            path: "Tests/TimeZone"
        )
    ]
)
