import Testing

@testable import CompletionTesting

@Suite(.completion(imports: ["Fixture"], record: .never))
struct NumberedCompletionTests {
    @Test func singleMarkerInHelper() {
        func client(_ argument: String) -> String { "tree(using: \(argument))" }
        assertCompletions(.names, matching: \.isStaticMethod) {
            client(".1️⃣")
        } matches: {
            """
            kruskal
            prim
            """
        }
    }

    @Test func independentContextsInSourceOrder() {
        assertCompletions(.labels, matching: \.isStaticMethod) {
            """
            let café = "☕️"
            tree(using: .2️⃣)
            route(using: .1️⃣)
            """
        } matches: {
            """
            2️⃣
            kruskal()
            prim()

            1️⃣
            shortest()
            shortest(limit:)
            """
        }
    }

    @Test func filterAppliesToEachPoint() {
        assertCompletions(.names, matching: \.isEnumCase) {
            """
            enum Mode { case slow, fast }
            let value: Mode = .1️⃣
            tree(using: .2️⃣)
            """
        } matches: {
            """
            1️⃣
            fast
            slow

            2️⃣
            (none)
            """
        }
    }

    @Test func literalKeycapsAreData() throws {
        let snippet = """
            // 1️⃣
            let note = "2️⃣"
            let pattern = #/4️⃣/#
            /* 3️⃣ */ route(using: .1️⃣)
            """
        let items = try completions(in: snippet).filter(\.isStaticMethod)
        #expect(items.map(\.name).sorted() == ["shortest()", "shortest(limit:)"])
    }

    @Test func singleRawQueryMatchesLegacyCursor() throws {
        let expected = try completions(in: "tree(using: .#^HERE^#)").map(\.name).sorted()
        for marker in ["1️⃣", "1\u{20E3}", "9️⃣"] {
            let actual = try completions(in: "tree(using: .\(marker))")
            #expect(actual.map(\.name).sorted() == expected)
        }
    }

    @Test func duplicateAndMixedMarkersAreDiagnosed() {
        for (snippet, message) in [
            ("tree(using: .1️⃣)\nroute(using: .1\u{20E3})", "Cursor 1️⃣ appears twice"),
            ("tree(using: .1️⃣)\nroute(using: .#^HERE^#)", "Use numbered cursors throughout"),
            ("tree(using: .#^HERE^#)\nroute(using: .2️⃣)", "Use numbered cursors throughout"),
        ] {
            #expect {
                try CompletionInput.parse(snippet, imports: [])
            } throws: { error in
                String(describing: error).contains(message)
            }
        }
    }

    @Test func rawQueriesRejectAmbiguousInput() {
        for source in ["tree(using: .1️⃣)\nroute(using: .2️⃣)", ".1️⃣ .1️⃣", "let x = 1 // 1️⃣"] {
            #expect(throws: (any Error).self) { try completions(in: source) }
        }
    }
}
