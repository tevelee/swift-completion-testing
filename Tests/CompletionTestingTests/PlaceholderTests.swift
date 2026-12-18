import Testing

@testable import CompletionTesting

@Suite(.completion(placeholders: ["<tree>", "<route>"], imports: ["Fixture"], record: .never))
struct PlaceholderTests {
    @Test func markersLabelTheSnapshotInSourceOrder() {
        assertCompletions(.names, matching: \.isStaticMethod) {
            """
            let café = "☕️"
            route(using: .<route>)
            tree(using: .<tree>)
            """
        } matches: {
            """
            <route>
            shortest

            <tree>
            kruskal
            prim
            """
        }
    }

    @Test func assertionReplacesSuiteDefaults() {
        assertCompletions(.signatures, placeholders: ["|"], matching: \.isStaticMethod) {
            "route(using: .|)"
        } matches: {
            """
            shortest() → Route
            shortest(limit: Int) → Route
            """
        }
    }

    @Test(.completion(placeholders: ["/*here*/"]))
    func commentShapedMarker() throws {
        let snippet = """
            let note = "/*here*/"
            // /*here*/
            let pattern = #/abc/*here*/def/#
            tree(using: ./*here*/)
            """
        let items = try completions(in: snippet)
        #expect(items.filter(\.isStaticMethod).map(\.baseName).sorted() == ["kruskal", "prim"])
    }

    @Test func nestedDefaults() async throws {
        let query = "tree(using: .<tree>)"
        try await withCompletionTesting(placeholders: ["🧭"]) {
            await Task.yield()
            #expect(throws: (any Error).self) { try completions(in: query) }
            let items = try completions(in: "tree(using: .🧭)")
            #expect(items.contains { $0.baseName == "prim" })
            try withCompletionTesting(placeholders: defaultCompletionPlaceholders) {
                let restored = try completions(in: "tree(using: .1️⃣)")
                #expect(restored.contains { $0.baseName == "prim" })
            }
        }
        let items = try completions(in: query)
        #expect(items.contains { $0.baseName == "prim" })
    }

    @Test func singleRawQueryAndReplacement() throws {
        let items = try completions(in: "tree(using: .<#cursor#>)", placeholders: ["<#cursor#>"])
        #expect(items.filter(\.isStaticMethod).count == 2)
        #expect(throws: (any Error).self) { try completions(in: "tree(using: .1️⃣)") }
    }

    @Test func longestMatchAndUTF8Offsets() throws {
        let inputs = try CompletionInput.parse(
            "let café = 5\nfoo(.||, .|)", imports: ["Fixture"], placeholders: ["|", "||"])
        #expect(inputs.map(\.marker) == ["||", "|"])
        let prefix = "import Fixture\nlet café = 5\nfoo(."
        #expect(inputs.map(\.offset) == [prefix.utf8.count, (prefix + "<#suggestion#>, .").utf8.count])
    }

    @Test func extendTheDefaults() throws {
        let markers = defaultCompletionPlaceholders + ["<more>"]
        let snippet = markers.map { "tree(using: .\($0))" }.joined(separator: "\n")
        let inputs = try CompletionInput.parse(snippet, imports: [], placeholders: markers)
        #expect(inputs.map(\.marker) == ["1️⃣", "2️⃣", "3️⃣", "4️⃣", "5️⃣", "6️⃣", "7️⃣", "8️⃣", "9️⃣", "0️⃣", "<more>"])
    }

    @Test func unconfiguredMarkerRequiresExplicitOptIn() throws {
        let marker = "#^HERE^#"
        let source = "tree(using: .\(marker))"
        #expect(throws: CompletionError.self) {
            try CompletionInput.parse(source, imports: [])
        }
        let choices = try completions(in: source, placeholders: [marker])
        #expect(choices.filter(\.isStaticMethod).map(\.baseName).sorted() == ["kruskal", "prim"])
    }

    @Test func invalidPlaceholders() {
        for markers in [[], ["|", ""], ["|", " "], ["|", "a\nb"], ["|", "|"], ["|", "1️⃣", "1\u{20E3}"]] {
            #expect(throws: CompletionError.self) {
                try CompletionInput.parse("foo(.|)", imports: [], placeholders: markers)
            }
        }
        #expect(throws: CompletionError.self) {
            try CompletionInput.parse("foo(.|, .|)", imports: [], placeholders: ["|"])
        }
    }
}
