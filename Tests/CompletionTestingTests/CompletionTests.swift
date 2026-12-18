import CompletionTesting
import Testing

@Test func contextualFactories() {
    assertCompletions(.names, imports: ["Fixture"], matching: \.isStaticMethod) {
        "tree(using: .#^HERE^#)"
    } matches: {
        """
        kruskal
        prim
        """
    }
}

@Test func overloadLabels() {
    assertCompletions(imports: ["Fixture"], matching: \.isStaticMethod) {
        "route(using: .#^HERE^#)"
    } matches: {
        """
        shortest()
        shortest(limit:)
        """
    }
}

@Test func fullSignatures() {
    assertCompletions(.signatures, imports: ["Fixture"], matching: \.isStaticMethod) {
        "route(using: .#^HERE^#)"
    } matches: {
        """
        shortest() → Route
        shortest(limit: Int) → Route
        """
    }
}

@Test func unicodeBeforeCursor() {
    assertCompletions(matching: \.isEnumCase) {
        """
        enum Color { case green, blue }
        let café: Color = .#^HERE^#
        """
    } matches: {
        """
        blue
        green
        """
    }
}

@Test func missingOrAmbiguousCursor() {
    for source in ["let x = 1", "x.#^HERE^# + y.#^HERE^#"] {
        #expect(throws: (any Error).self) { try completions(in: source) }
    }
}

@Test func overloadsRemainAvailable() throws {
    let choices = try completions(in: "route(using: .#^HERE^#)", imports: ["Fixture"])
        .filter(\.isStaticMethod)
    #expect(choices.map(\.baseName) == ["shortest", "shortest"])
    #expect(choices.allSatisfy { $0.module == "Fixture" })
}

@Test func collapseOverloads() {
    assertCompletions(.names, imports: ["Fixture"], matching: \.isStaticMethod, record: .never) {
        "route(using: .#^HERE^#)"
    } matches: {
        "shortest"
    }
}

@Test func conditionalAPI() throws {
    let source = """
        enum Mode {
            case fast
            #if EXPERIMENTAL
            case thorough
            #endif
        }
        let mode: Mode = .#^HERE^#
        """
    let normal = try completions(in: source).filter(\.isEnumCase)
    let experimental = try completions(in: source, flags: ["-D", "EXPERIMENTAL"]).filter(\.isEnumCase)
    #expect(normal.map(\.name) == ["fast"])
    #expect(experimental.map(\.name).sorted() == ["fast", "thorough"])
}
