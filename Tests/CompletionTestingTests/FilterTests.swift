import CompletionTesting
import Testing

@Suite(.completion(record: .never))
struct FilterTests {
    @Test func members() {
        let source = """
            struct Photo {
                let width: Int
                func crop(to size: Int) {}
                func crop(to size: Double) {}
                func copy() {}
            }
            Photo(width: 8).1️⃣
            """
        assertCompletions(.signatures, matching: .methods.and(.named("crop"))) {
            source
        } matches: {
            """
            crop(to: Double) → Void
            crop(to: Int) → Void
            """
        }
        assertCompletions(matching: .properties.or(.named("copy()")).and(.declaredBy("Photo"))) {
            source
        } matches: {
            """
            copy
            width
            """
        }
    }

    @Test func staticFactories() {
        assertCompletions(.labels, imports: ["Fixture"], matching: .staticMethods.and(.module("Fixture"))) {
            "route(using: .1️⃣)"
        } matches: {
            """
            shortest()
            shortest(limit:)
            """
        }
    }

    @Test func genericSignatures() {
        assertCompletions(matching: .associatedTypes) {
            "protocol Model { associatedtype ID }; func load<M: Model>(_ model: M, id: M.1️⃣) {}"
        } matches: {
            "ID"
        }
        assertCompletions(matching: .protocols.and(.module("main"))) {
            "protocol Displayable {}; struct Display {}; func show<T: Dis1️⃣>(_ item: T) {}"
        } matches: {
            "Displayable"
        }
    }

    @Test func rawFilters() throws {
        let types = try completions(in: "let value: Str1️⃣", matching: .types.and(.not(.protocols)))
        #expect(types.contains { $0.name == "String" })
        #expect(!types.contains { $0.name == "StringProtocol" })
        let keywords = try completions(in: "fu1️⃣", matching: .keywords)
        #expect(keywords.map(\.name) == ["func"])
        let cases = try completions(in: "enum Size { case small, large }; let s: Size = .1️⃣", matching: .enumCases)
        #expect(cases.map(\.name).sorted() == ["large", "small"])
    }
}
