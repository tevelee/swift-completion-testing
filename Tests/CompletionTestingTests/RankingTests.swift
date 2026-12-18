import Testing

@testable import CompletionTesting

@Suite(.completion(record: .never))
struct RankingTests {
    @Test func rankedFuzzyPrefix() {
        assertCompletions(.names, prefix: .fuzzy, limit: 1) {
            "fu1️⃣"
        } matches: {
            "func"
        }
    }

    @Test func filterBeforeLimitAtEachCursor() {
        assertCompletions(imports: ["Fixture"], limit: 1, matching: .named("prim").or(.named("shortest"))) {
            """
            tree(using: .1️⃣)
            route(using: .2️⃣)
            """
        } matches: {
            """
            1️⃣
            prim

            2️⃣
            shortest
            """
        }
    }

    @Test func distinctResultsRetainTheirFirstRankAndAllOrigins() throws {
        let source = """
            protocol A {}
            protocol B {}
            extension A { static func zeta(id: Int) {} }
            extension B { static func zeta(id: Double) {} }
            struct Store: A, B {
                static func alpha() {}
                static func beta() {}
            }
            Store.1️⃣
            """
        let items = try completions(in: source, matching: .staticMethods)
        let zeta = items.filter { $0.baseName == "zeta" }
        let beta = try #require(items.first { $0.baseName == "beta" })
        let alpha = try #require(items.first { $0.baseName == "alpha" })
        let ordered = zeta + [beta, alpha]
        #expect(CompletionOrigins.conflicts.lines(for: ordered, format: .names, limit: 2) == ["zeta // A, B", "beta"])
        #expect(CompletionOrigins.never.lines(for: ordered, format: .names) == ["alpha", "beta", "zeta"])
    }
}
