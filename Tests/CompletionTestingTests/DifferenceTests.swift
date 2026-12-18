import CompletionTesting
import Testing

@Suite(.completion(record: .never))
struct DifferenceTests {
    @Test func addedAssociatedType() {
        assertCompletionDifference(matching: .associatedTypes) {
            """
            protocol Graph { associatedtype Vertex }
            protocol IncidenceGraph: Graph { associatedtype OutgoingEdges }
            func basic<G: Graph>(_ graph: G, _: G.1️⃣) {}
            func richer<G: IncidenceGraph>(_ graph: G, _: G.2️⃣) {}
            """
        } matches: {
            "+ OutgoingEdges"
        }
    }

    @Test func sourceOrderAndOverloads() {
        assertCompletionDifference(.signatures, matching: .methods) {
            """
            struct Before {
                func send(to user: Int) {}
                func send(to user: String) {}
            }
            struct After {
                func send(to user: String) {}
                func send(to user: Double) {}
            }
            Before().2️⃣
            After().1️⃣
            """
        } matches: {
            """
            - send(to: Int) → Void
            + send(to: Double) → Void
            """
        }
    }

    @Test func identicalFilteredResults() {
        assertCompletionDifference(.names, placeholders: ["<left>", "<right>"], matching: \.isEnumCase) {
            """
            enum A { case red, green }
            enum B { case red, blue }
            let a: A = .r<left>
            let b: B = .r<right>
            """
        } matches: {
            "(no changes)"
        }
    }

    @Test(.completion(format: .labels, imports: ["Fixture"]))
    func inheritsFormat() {
        assertCompletionDifference(matching: .staticMethods) {
            """
            tree(using: .1️⃣)
            route(using: .2️⃣)
            """
        } matches: {
            """
            - kruskal()
            - prim()
            + shortest()
            + shortest(limit:)
            """
        }
    }
}
