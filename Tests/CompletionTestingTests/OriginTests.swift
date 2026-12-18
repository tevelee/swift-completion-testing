import CompletionTesting
import Testing

@Suite(.completion(origins: .conflicts, record: .never))
struct OriginTests {
    private let client = """
        protocol Weighted {}
        protocol Unweighted {}
        extension Weighted {
            static func search(limit: Double) {}
            static func shortest() {}
        }
        extension Unweighted {
            static func search(limit: Int) {}
        }
        struct Graph: Weighted, Unweighted {}
        Graph.1️⃣
        """

    @Test func conflicts() {
        assertCompletions(.labels, matching: \.isStaticMethod) {
            client
        } matches: {
            """
            search(limit:) // Unweighted, Weighted
            shortest()
            """
        }
    }

    @Test func signatures() {
        assertCompletions(.signatures, matching: \.isStaticMethod) {
            client
        } matches: {
            """
            search(limit: Double) → Void // Weighted
            search(limit: Int) → Void // Unweighted
            shortest() → Void
            """
        }
    }

    @Test func rawDeclarationsAndFiltering() throws {
        let items = try completions(in: client).filter { $0.baseName == "search" }
        #expect(items.compactMap(\.declaringType).sorted() == ["Unweighted", "Weighted"])
        func fromWeighted(_ item: Completion) -> Bool { item.declaringType == "Weighted" }
        assertCompletions(.names, matching: fromWeighted) {
            client
        } matches: {
            """
            search
            shortest
            """
        }
    }

    @Test func perCursor() {
        assertCompletions(.names, matching: \.isStaticMethod) {
            """
            struct Graph: A, B {}
            struct Other: A {}
            protocol A {}
            protocol B {}
            extension A { static func visit(depth: Int) {} }
            extension B { static func visit(depth: Double) {} }
            Graph.1️⃣
            Other.2️⃣
            """
        } matches: {
            """
            1️⃣
            visit // A, B

            2️⃣
            visit
            """
        }
    }

    @Test(.completion(imports: ["Fixture"]))
    func sameProtocolOverloads() {
        assertCompletions(.names, matching: \.isStaticMethod) {
            "route(using: .1️⃣)"
        } matches: {
            "shortest"
        }
        assertCompletions(.names, origins: .always, matching: \.isStaticMethod) {
            "route(using: .1️⃣)"
        } matches: {
            "shortest // Route (Fixture)"
        }
    }

    @Test func nestedTypeAndConformance() throws {
        let items = try completions(
            in: """
                protocol Runnable { func run() }
                struct Outer {
                    struct Worker: Runnable { func run() {} }
                }
                Outer.Worker().1️⃣
                """)
        let method = try #require(items.first { $0.name == "run()" })
        #expect(method.declaringType == "Outer.Worker")
    }

    @Test func sameBaseNameWithDifferentLabels() {
        let snippet = """
            protocol A {}
            protocol B {}
            extension A { static func visit(depth: Int) {} }
            extension B { static func visit(limit: Int) {} }
            struct Graph: A, B {}
            Graph.1️⃣
            """
        assertCompletions(.names, matching: \.isStaticMethod) {
            snippet
        } matches: {
            "visit // A, B"
        }
        assertCompletions(.labels, matching: \.isStaticMethod) {
            snippet
        } matches: {
            """
            visit(depth:)
            visit(limit:)
            """
        }
    }

    @Test func constrainedExtension() throws {
        let items = try completions(
            in: """
                extension Array where Element == Int { func localMember() {} }
                [1].1️⃣
                """)
        let method = try #require(items.first { $0.name == "localMember()" })
        #expect(method.declaringType == "Array")
    }

    @Test func assertionOverridesSuite() {
        assertCompletions(.names, origins: .never, matching: \.isStaticMethod) {
            client
        } matches: {
            """
            search
            shortest
            """
        }
    }

    @Test func scopedOverride() {
        withCompletionTesting(origins: .always) {
            assertCompletions(.names, matching: \.isStaticMethod) {
                client
            } matches: {
                """
                search // Unweighted, Weighted
                shortest // Weighted
                """
            }
        }
    }
}
