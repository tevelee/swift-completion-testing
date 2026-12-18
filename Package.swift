// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "swift-completion-testing",
    platforms: [.macOS(.v13)],
    products: [.library(name: "CompletionTesting", targets: ["CompletionTesting"])],
    dependencies: [
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.7")
    ],
    targets: [
        .target(name: "CSourceKit", linkerSettings: [.linkedLibrary("dl")]),
        .target(
            name: "CompletionTesting",
            dependencies: [
                "CSourceKit",
                .product(name: "InlineSnapshotTesting", package: "swift-snapshot-testing"),
            ]
        ),
        .target(name: "Fixture", path: "Tests/Fixture"),
        .testTarget(name: "CompletionTestingTests", dependencies: ["CompletionTesting", "Fixture"]),
    ]
)
