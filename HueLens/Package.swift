// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HueLens",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(name: "HueLensCore", targets: ["HueLensCore"]),
        .library(name: "HueLensUI", targets: ["HueLensUI"]),
        .library(name: "HueLensIntents", targets: ["HueLensIntents"]),
    ],
    targets: [
        .target(
            name: "HueLensCore",
            path: "Sources/HueLensCore"
        ),
        .target(
            name: "HueLensUI",
            dependencies: ["HueLensCore"],
            path: "Sources/HueLensUI"
        ),
        .target(
            name: "HueLensIntents",
            dependencies: ["HueLensCore"],
            path: "Sources/HueLensIntents"
        ),
        .testTarget(
            name: "HueLensCoreTests",
            dependencies: ["HueLensCore"],
            path: "Tests/HueLensCoreTests",
            resources: [.copy("Fixtures")]
        ),
    ]
)
