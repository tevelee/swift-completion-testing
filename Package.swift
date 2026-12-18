// swift-tools-version: 6.2
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "swift-completion-testing",
    platforms: [.macOS(.v13)],
    products: [.library(name: "CompletionTesting", targets: ["CompletionTesting"])],
    dependencies: [
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.7"),
        .package(url: "https://github.com/swiftlang/swift-syntax", "602.0.0"..<"605.0.0"),
    ],
    targets: [
        .target(name: "CSourceKit", linkerSettings: [.linkedLibrary("dl")]),
        .target(
            name: "CompletionTesting",
            dependencies: [
                "CSourceKit",
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "InlineSnapshotTesting", package: "swift-snapshot-testing"),
            ]
        ),
        .target(name: "Fixture", path: "Tests/Fixture"),
        .target(name: "CWeather", path: "Tests/CWeather"),
        .target(name: "CAltitude", path: "Tests/CAltitude"),
        .systemLibrary(name: "SystemPoint", path: "Tests/SystemPoint"),
        .target(name: "FixtureMacros", dependencies: ["FixtureMacrosPlugin"], path: "Tests/FixtureMacros"),
        .macro(
            name: "FixtureMacrosPlugin",
            dependencies: [
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            ],
            path: "Tests/FixtureMacrosPlugin"
        ),
        .testTarget(
            name: "CompletionTestingTests",
            dependencies: ["CompletionTesting", "Fixture", "CWeather", "CAltitude", "SystemPoint", "FixtureMacros"]
        ),
    ]
)
