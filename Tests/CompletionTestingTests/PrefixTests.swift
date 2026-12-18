import Testing

@testable import CompletionTesting

@Suite(.completion(record: .never))
struct PrefixTests {
    @Test(arguments: [CompletionPrefix?.none, .literal, .fuzzy, .disabled])
    func bareDotsPreserveFunctionSignatures(prefix: CompletionPrefix?) throws {
        try withCompletionTesting(prefix: prefix) {
            assertCompletions(.signatures, imports: ["Fixture"], matching: \.isStaticMethod) {
                "route(using: .1️⃣)"
            } matches: {
                """
                shortest() → Route
                shortest(limit: Int) → Route
                """
            }

            let source = """
                struct Search {
                    func find(id: Int) -> String { "" }
                    func find(id: String) -> String { "" }
                }
                let search = Search()
                search.1️⃣
                """
            assertCompletions(.signatures, matching: { $0.declaringType == "Search" }) {
                source
            } matches: {
                """
                find(id: Int) → String
                find(id: String) → String
                """
            }

            let original = try completions(in: source, prefix: .disabled)
            let current = try completions(in: source)
            #expect(current.map(CompletionFormat.signatures.render) == original.map(CompletionFormat.signatures.render))
        }
    }

    @Test func keyword() {
        assertCompletions {
            "fu1️⃣"
        } matches: {
            "func"
        }
    }

    @Test func typesAndValues() throws {
        let types = try completions(in: "let address: Str1️⃣")
        #expect(types.contains { $0.name == "String" })
        #expect(types.allSatisfy { $0.name.hasPrefix("Str") })

        let values = try completions(
            in: """
                func ship() {
                    let shippingAddress = "Budapest"
                    _ = shippingAd1️⃣
                }
                """)
        #expect(values.map(\.name) == ["shippingAddress"])
        #expect(values.first?.typeName == "String")
    }

    @Test func argumentLabels() {
        assertCompletions {
            """
            func invite(email: String) {}
            func invite(phone: String) {}
            invite(em1️⃣)
            """
        } matches: {
            "email:"
        }
    }

    @Test func multipleContextsAndSignatures() {
        assertCompletions(.signatures) {
            """
            struct Editor {
                var title: String
                func insert(at index: Int) {}
                func insert(at location: String) {}
            }
            let editor = Editor(title: "Résumé")
            editor.ti2️⃣
            editor.ins1️⃣
            """
        } matches: {
            """
            2️⃣
            title → String

            1️⃣
            insert(at: Int) → Void
            insert(at: String) → Void
            """
        }
    }

    @Test func enumCases() {
        assertCompletions(matching: \.isEnumCase) {
            """
            enum Mode { case day, dark, light }
            let value: Mode = .da1️⃣
            """
        } matches: {
            """
            dark
            day
            """
        }
    }

    @Test func moduleAndAttribute() throws {
        let modules = try completions(in: "import Found1️⃣")
        #expect(modules.contains { $0.name == "Foundation" })
        #expect(modules.allSatisfy { $0.name.hasPrefix("Found") })
        let attributes = try completions(in: "@MainAc1️⃣")
        #expect(attributes.contains { $0.name == "MainActor" })
    }

    @Test func emptyMatch() throws {
        let snippet = "struct Example { var value: Int }; Example(value: 1).xyzzy1️⃣"
        #expect(try completions(in: snippet).isEmpty)
        assertCompletions {
            snippet
        } matches: {
            "(none)"
        }
    }

    @Test func customPlaceholdersAndUnicode() throws {
        let source = """
            let note = "café|"
            // café|
            let caféNumber = 3
            _ = café|
            """
        let items = try completions(in: source, placeholders: ["|"])
        #expect(items.map(\.name) == ["caféNumber"])
    }

    @Test func independentPrefixesAndByteOffsets() throws {
        let inputs = try CompletionInput.parse(
            "let café = 5\nroute(using: .sho1️⃣)\ntree(using: .2️⃣)", imports: ["Fixture"])
        let start = "import Fixture\nlet café = 5\nroute(using: ."
        #expect(inputs.map(\.prefix) == ["sho", ""])
        #expect(inputs[0].source == start + ")\ntree(using: .<#suggestion#>)")
        #expect(inputs[0].offset == start.utf8.count)
        #expect(inputs[1].offset == (start + "<#suggestion#>)\ntree(using: .").utf8.count)
        #expect(throws: CompletionError.self) {
            try CompletionInput.parse("foo1️⃣bar2️⃣", imports: [])
        }
    }

    @Test func caseSensitiveFilteringPreservesOrigins() {
        assertCompletions(.labels, origins: .conflicts) {
            """
            protocol First {}
            protocol Second {}
            extension First { static func select(id: Int) {} }
            extension Second { static func select(id: String) {} }
            struct Store: First, Second { static func Select() {} }
            Store.sele1️⃣
            """
        } matches: {
            "select(id:) // First, Second"
        }
    }
}
