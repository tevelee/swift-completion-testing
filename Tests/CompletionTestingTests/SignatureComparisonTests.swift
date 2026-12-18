import CompletionTesting
import Testing

@Suite(.completion(format: .names, record: .never))
struct SignatureComparisonTests {
    private var client: String {
        """
        struct Search {
            static func limited(to value: Int) -> Self { Self() }
            static func limited(to value: Double) -> Self { Self() }
        }
        let search: Search = .1️⃣
        """
    }

    @Test func names() {
        assertCompletions(matching: \.isStaticMethod) {
            client
        } matches: {
            "limited"
        }
    }

    @Test func labels() {
        assertCompletions(.labels, matching: \.isStaticMethod) {
            client
        } matches: {
            "limited(to:)"
        }
    }

    @Test func signatures() {
        assertCompletions(.signatures, matching: \.isStaticMethod) {
            client
        } matches: {
            """
            limited(to: Double) → Search
            limited(to: Int) → Search
            """
        }
    }

    @Test func multipleSignatures() {
        assertCompletions(.signatures, imports: ["Fixture"], matching: \.isStaticMethod) {
            """
            tree(using: .1️⃣)
            route(using: .2️⃣)
            """
        } matches: {
            """
            1️⃣
            kruskal() → SpanningTree
            prim() → SpanningTree

            2️⃣
            shortest() → Route
            shortest(limit: Int) → Route
            """
        }
    }
}
