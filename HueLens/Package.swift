// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HueLens",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "HueLensCore", targets: ["HueLensCore"]),
        .library(name: "HueLensUI", targets: ["HueLensUI"]),
        .library(name: "HueLensIntents", targets: ["HueLensIntents"]),
    ],
    targets: [
        .target(
            name: "HueLensCore",
            path: "Sources/HueLensCore",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
        .target(
            name: "HueLensUI",
            dependencies: ["HueLensCore"],
            path: "Sources/HueLensUI",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
        .target(
            name: "HueLensIntents",
            dependencies: ["HueLensCore"],
            path: "Sources/HueLensIntents",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
        .testTarget(
            name: "HueLensCoreTests",
            dependencies: ["HueLensCore"],
            path: "Tests/HueLensCoreTests",
            resources: [.copy("Fixtures")]
        ),
    ]
)
