import CompletionTesting
import Testing

@Suite(.completion(mode: .library, format: .names, imports: ["Fixture"], flags: [.define("OUTER")], record: .never))
struct ConfigurationTests {
    @Test(.completion(flags: [.define("INNER")]))
    func testOverrides() {
        assertCompletions(mode: .main, flags: [.languageMode(.v6)], matching: \.isStaticMethod) {
            """
            #if OUTER && INNER && swift(>=6)
            route(using: .#^HERE^#)
            #endif
            """
        } matches: {
            "shortest"
        }
    }

    @Suite struct Nested {
        @Test func inheritsSettings() {
            assertCompletions(matching: \.isStaticMethod) {
                "func client() { route(using: .#^HERE^#) }"
            } matches: {
                "shortest"
            }
        }
    }

    @Test func scopedOverride() throws {
        withCompletionTesting(mode: .main, format: .labels) {
            assertCompletions(matching: \.isStaticMethod) {
                "route(using: .#^HERE^#)"
            } matches: {
                """
                shortest()
                shortest(limit:)
                """
            }
        }
        let items = try completions(in: "func client() { tree(using: .#^HERE^#) }")
        #expect(items.filter(\.isStaticMethod).count == 2)
    }

    @Test func parallelScopes() async throws {
        let snippet = """
            enum Mode {
                case normal
                #if SPECIAL
                case special
                #endif
            }
            func client() { let mode: Mode = .#^HERE^# }
            """
        @Sendable func modes(_ special: Bool) async throws -> [String] {
            try await withCompletionTesting(flags: special ? [.define("SPECIAL")] : []) {
                await Task.yield()
                return try completions(in: snippet).filter(\.isEnumCase).map(\.name).sorted()
            }
        }
        async let special = modes(true)
        async let normal = modes(false)
        let pair = try await (special, normal)
        #expect(pair.0 == ["normal", "special"])
        #expect(pair.1 == ["normal"])
    }
}
