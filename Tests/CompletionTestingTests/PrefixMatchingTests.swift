import Testing

@testable import CompletionTesting

@Suite(.completion(prefix: .fuzzy, record: .never))
struct PrefixMatchingTests {
    private let snippet = """
        struct Card {
            var shippingAddress: String
            var billingAddress: String
        }
        func edit(_ card: Card) {
            _ = card.shAd1️⃣
        }
        """

    @Test func fuzzyProperty() throws {
        assertCompletions(.signatures) {
            snippet
        } matches: {
            "shippingAddress → String"
        }
        let items = try completions(in: snippet)
        #expect(items.map(\.name) == ["shippingAddress"])
        #expect(items.first?.declaringType == "Card")
        #expect(try completions(in: snippet, prefix: .literal).isEmpty)
    }

    @Test func fuzzyOverloadsAndFilter() {
        assertCompletions(.signatures, origins: .conflicts, matching: \.isStaticMethod) {
            """
            protocol First {}
            protocol Second {}
            extension First { static func fetchUser(id: Int) {} }
            extension Second { static func fetchUser(id: String) {} }
            struct Store: First, Second { static let fetchUserCount = 0 }
            Store.feUs1️⃣
            """
        } matches: {
            """
            fetchUser(id: Int) → Void // First
            fetchUser(id: String) → Void // Second
            """
        }
    }

    @Test func independentSessions() {
        assertCompletions(.names, placeholders: ["|", "<second>"]) {
            """
            struct Client {
                var shippingAddress: String
                var billingAddress: String
            }
            func edit(_ client: Client) {
                _ = client.shAd|
                _ = client.biAd<second>
            }
            """
        } matches: {
            """
            |
            shippingAddress

            <second>
            billingAddress
            """
        }
    }

    @Test func noFuzzyMatch() {
        assertCompletions {
            "struct Box { var text: String }; Box(text: \"\").zzzxyz1️⃣"
        } matches: {
            "(none)"
        }
    }

    @Test(.completion(prefix: .literal))
    func scopedOverrides() async throws {
        #expect(try completions(in: snippet).isEmpty)
        let items = try await withCompletionTesting(prefix: .fuzzy) {
            await Task.yield()
            return try completions(in: snippet)
        }
        #expect(items.map(\.name) == ["shippingAddress"])
        #expect(try completions(in: snippet).isEmpty)
        assertCompletions(prefix: .fuzzy) {
            snippet
        } matches: {
            "shippingAddress"
        }
    }

    @Test func disabledPreservesExactCursor() throws {
        let inputs = try CompletionInput.parse("let café = foo1️⃣", imports: [], prefix: .disabled)
        let input = try #require(inputs.first)
        #expect(input.source == "let café = foo")
        #expect(input.offset == input.source.utf8.count)
        #expect(input.prefix.isEmpty)
    }

    @Test func bareCursorPreservesRawOrder() throws {
        let code = "enum Size { case small, large }; let value: Size = .1️⃣"
        let literal = try completions(in: code, prefix: .literal)
        let fuzzy = try completions(in: code)
        #expect(fuzzy.map(\.signature) == literal.map(\.signature))
    }
}
