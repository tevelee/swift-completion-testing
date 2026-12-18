import CompletionTesting
import Foundation
import Testing

@Suite(.completion(record: .never))
struct EnvironmentTests {
    @Test(.completion(flags: [.define("SHARED")]))
    func featureFlags() {
        assertCompletionDifference(to: .init(flags: [.define("EXPERIMENTAL")]), matching: .enumCases) {
            """
            enum Mode {
                case standard
                #if EXPERIMENTAL && SHARED
                case preview
                #endif
            }
            let mode: Mode = .1️⃣
            """
        } matches: {
            "+ preview"
        }
    }

    @Test func importsAndMode() {
        assertCompletionDifference(
            from: .init(mode: .library, imports: ["Fixture"]), to: .init(mode: .main),
            matching: .module("Fixture").and(.named("SpanningTree"))
        ) {
            "func use(_ value: Span1️⃣) {}"
        } matches: {
            "- SpanningTree"
        }
    }

    @Test func separatelyBuiltModules() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        func build(_ variant: String) throws -> CompletionEnvironment {
            let directory = root.appendingPathComponent(variant)
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            let source = directory.appendingPathComponent("Transport.swift")
            try """
            public enum Vehicle {
                case train
                #if FULL
                case ferry
                #endif
            }
            """.write(to: source, atomically: true, encoding: .utf8)
            let compiler = Process()
            compiler.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            compiler.arguments = ["swiftc", "-emit-module", "-D", variant, "-module-name", "Transport", source.path]
            compiler.currentDirectoryURL = directory
            try compiler.run()
            compiler.waitUntilExit()
            try #require(compiler.terminationStatus == 0)
            return CompletionEnvironment(flags: [.importPath(directory)])
        }
        let basic = try build("BASIC")
        let full = try build("FULL")
        assertCompletionDifference(from: basic, to: full, imports: ["Transport"], matching: \.isEnumCase) {
            "let vehicle: Vehicle = .1️⃣"
        } matches: {
            "+ ferry"
        }
    }
}
