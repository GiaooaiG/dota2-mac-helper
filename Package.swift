// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "DotaMacHelper",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "DotaMacHelperCore",
            targets: ["DotaMacHelperCore"]
        ),
    ],
    targets: [
        .target(
            name: "DotaMacHelperCore",
            path: "Sources/DotaMacHelper/Core",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
        .testTarget(
            name: "DotaMacHelperCoreTests",
            dependencies: ["DotaMacHelperCore"],
            path: "Tests/DotaMacHelperCoreTests",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
    ]
)
