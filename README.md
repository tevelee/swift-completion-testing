# CompletionTesting

Test what developers discover as they type Swift. Place `1️⃣` at a completion point and compare SourceKit’s suggestions with an inline snapshot.

Can you invite a teammate by email or by phone? Test what appears when someone types `invite(`.

```swift
import CompletionTesting
import Testing

@Test func invitationOptions() {
    assertCompletions {
        """
        func invite(email: String) {}
        func invite(phone: String) {}
        invite(1️⃣)
        """
    } matches: {
        """
        email:
        phone:
        """
    }
}
```

Adding `func invite(username: String)` changes what callers discover, even if every existing call still compiles. The test shows the new option in the diff.

```diff
 email:
 phone:
+username:
```

[Get started](#getting-started) · [Compare completions](#compare-what-becomes-available) · [Compare builds](#compare-build-configurations) · [Exclude suggestions](#rule-out-unwanted-suggestions) · [Test a prefix](#test-a-prefix) · [Choose snapshot detail](#choose-snapshot-detail)

## Getting started

Use Swift 6.2 or newer on a macOS or Linux host with SourceKit installed. Add the package to your manifest.

```swift
.package(url: "https://github.com/tevelee/swift-completion-testing.git", from: "0.5.0")
```

Add the product alongside the library under test in your test target’s dependencies.

```swift
.product(name: "CompletionTesting", package: "swift-completion-testing")
```

Import `CompletionTesting` and `Testing` in your test file. Start with just the snippet and let the library write the expected output.

```swift
@Test func deliveryOptions() {
    assertCompletions(matching: \.isEnumCase) {
        """
        enum Delivery { case express, standard }
        let method: Delivery = .1️⃣
        """
    }
}
```

Run `swift test`. The first run records a `matches` closure containing `express` and `standard` and reports a failure. Review the snapshot, then rerun the test. Use `record: .never` in CI to prevent writes and `record: .all` to refresh a snapshot deliberately.

## Compare two positions

A draft can be sent. A sent message has a receipt. Both have a subject. Check both states in one test so an accidental move of `send()` to an unconstrained extension shows up immediately.

```swift
@Test func messageLifecycle() {
    assertCompletions(.signatures, matching: { $0.declaringType == "Message" }) {
        """
        enum Draft {}
        enum Sent {}
        struct Message<State> { let subject: String }

        extension Message where State == Draft {
            func send() -> Message<Sent> { .init(subject: subject) }
        }

        extension Message where State == Sent {
            var receipt: Int { 42 }
        }

        let draft = Message<Draft>(subject: "Hello")
        draft.1️⃣
        draft.send().2️⃣
        """
    } matches: {
        """
        1️⃣
        send() → Message<Sent>
        subject → String

        2️⃣
        receipt → Int
        subject → String
        """
    }
}
```

A single cursor produces a plain list. Multiple cursors label their own sections in source order. The predicate above keeps declarations on `Message`, so the snapshot includes both properties and methods and skips the `self` keyword.

Use a different keycap from `0️⃣` through `9️⃣` at each position. Keycaps inside comments, string text and regex literals stay intact. For each query, the other positions become editor placeholders. Use separate snippets when one position needs a concrete choice at another.

## Compare what becomes available

Does a stronger generic constraint unlock the right associated types? `assertCompletionDifference` compares two cursors in source order. The snapshot shows only what disappears (`-`) and what appears (`+`).

```swift
@Test func graphCapabilities() {
    assertCompletionDifference(imports: ["Graphs"], matching: .associatedTypes) {
        """
        func basic<G: Graph>(_ graph: G, _: G.1️⃣) {}
        func richer<G: IncidenceGraph>(_ graph: G, _: G.2️⃣) {}
        """
    } matches: {
        "+ OutgoingEdges"
    }
}
```

Both positions offer `VertexDescriptor` and `EdgeDescriptor`. Only `IncidenceGraph` adds `OutgoingEdges`. The example uses [Swift Graphs](https://github.com/tevelee/swift-graphs). Choose `.signatures` to catch changed overloads, or `origins: .always` to catch a change of declaring protocol. Identical results produce `(no changes)`.

## Compare build configurations

Use one cursor with `from:` or `to:` to compare the same call site under different compiler settings. An omitted side inherits the shared settings.

```swift
@Test func experimentalDelivery() {
    assertCompletionDifference(to: .init(flags: [.define("EXPRESS")]), matching: .enumCases) {
        """
        enum Delivery {
            case standard
            #if EXPRESS
            case express
            #endif
        }
        let method: Delivery = .1️⃣
        """
    } matches: {
        "+ express"
    }
}
```

Each `CompletionEnvironment` can change the snippet’s mode, imports and flags. To compare package traits, build the dependency twice with different traits and supply the two module directories through `.importPath`. [Configuration examples](Sources/CompletionTesting/CompletionTesting.docc/Configuration.md) cover this setup.

## Rule out unwanted suggestions

Use `assertNoCompletions` when unrelated additions should leave a test green. For example, a minimum spanning tree query should never suggest Dijkstra.

```swift
@Test func spanningTreesExcludeDijkstra() {
    assertNoCompletions(imports: ["Graphs"], matching: .named("dijkstra")) {
        """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.minimumSpanningTree(using: .1️⃣)
        }
        """
    }
}
```

The assertion checks every cursor and reports unexpected signatures and available origins. A missing cursor or an empty unfiltered SourceKit response fails the test.

Use the same filters for snapshots, differences and raw queries.

| To select | Pass to `matching:` |
| --- | --- |
| Methods or properties | `.methods`, `.instanceMethods`, `.staticMethods`, `.properties` |
| Types and cases | `.types`, `.protocols`, `.associatedTypes`, `.enumCases` |
| Keywords | `.keywords` |
| One operation or overload | `.named("send")`, `.named("send(to:)")` |
| A module or declaring type | `.module("Graphs")`, `.declaredBy("Message")` |
| Combined conditions | `.methods.and(.module("Graphs"))`, `.properties.or(.methods)`, `.not(.keywords)` |

## Check a type or a local variable

A type annotation or an expression can bring hundreds of names into scope. Use `completions(in:)` with a single cursor to check just the suggestion you care about. The raw results preserve SourceKit’s order and overloads.

```swift
@Test func shippingAddressInScope() throws {
    let types = try completions(in: """
        struct ShippingAddress {}
        let address: 1️⃣
        """)
    #expect(types.contains { $0.name == "ShippingAddress" })

    let values = try completions(in: """
        func ship() {
            let shippingAddress = "Budapest"
            _ = 1️⃣
        }
        """)
    #expect(values.contains { $0.name == "shippingAddress" && $0.typeName == "String" })
}
```

## Test a prefix

Leave the start of a word in the snippet. By default, CompletionTesting asks SourceKit for suggestions at the start of that word and keeps names that begin with the exact text you typed.

```swift
@Test func functionKeyword() {
    assertCompletions {
        "fu1️⃣"
    } matches: {
        "func"
    }
}
```

The same cursor works in different Swift contexts. These examples show individual suggestions. The full list depends on what’s in scope.

| Snippet | Example suggestion |
| --- | --- |
| `let name: Str1️⃣` | `String` |
| `import Found1️⃣` | `Foundation` |
| `@MainAc1️⃣` | `MainActor` |
| `"hello".up1️⃣` | `uppercased()` |
| `invite(em1️⃣)` with the overloads above | `email:` |
| `let method: Delivery = .ex1️⃣` | `express` |

For abbreviations, ask SourceKit to do the matching with `prefix: .fuzzy`. The snapshot format is independent of the way you match names.

```swift
@Test func addressByAbbreviation() {
    assertCompletions(.signatures, prefix: .fuzzy) {
        """
        struct Card {
            var shippingAddress: String
            var billingAddress: String
        }
        func edit(_ card: Card) {
            _ = card.shAd1️⃣
        }
        """
    } matches: {
        "shippingAddress → String"
    }
}
```

Use `completions(in:prefix:)` to inspect the ranked results before snapshot sorting. Fuzzy results can vary across toolchains. Use `.literal` (the default) for case-sensitive prefixes or `.disabled` to leave the word in the snippet and query at the exact cursor. A bare cursor such as `card.1️⃣` returns the same candidates in all three modes.

Each cursor has its own prefix. The `matching` predicate runs on the results for each position, so you can still narrow a query to enum cases, static methods or declarations from a particular module.

## Choose snapshot detail

By default, snapshots filter suggestions first, then sort and deduplicate the rendered lines. Choose how much of each suggestion matters to your test.

| Format | Example | What changes the snapshot |
| --- | --- | --- |
| `.names` (default) | `limited` | Adding or removing a base name |
| `.labels` | `limited(to:)` | Changing argument labels |
| `.signatures` | `limited(to: Int) → Search` | Changing displayed parameter, result or property types |
| `.insertions` | `limited(to: <#Int#>)` | Changing the proposed call or its placeholders |
| `.documentation` | `limited(to:) // Caps the search.` | Editing the brief documentation summary |

For example, these overloads share both a base name and an argument label. The `.signatures` format distinguishes the two parameter types.

```swift
@Test func limitTypes() {
    assertCompletions(.signatures, matching: \.isStaticMethod) {
        """
        struct Search {
            static func limited(to value: Int) -> Self { Self() }
            static func limited(to value: Double) -> Self { Self() }
        }
        let search: Search = .1️⃣
        """
    } matches: {
        """
        limited(to: Double) → Search
        limited(to: Int) → Search
        """
    }
}
```

## Check insertion text and Quick Help

What happens when someone accepts the suggestion? `.insertions` shows the proposed text with readable editor placeholders. `.documentation` pairs each name with SourceKit’s brief summary.

```swift
@Test func sendingAMessage() {
    let source = """
        struct Message {
            /// Sends the message.
            func send(to user: String) {}
        }
        Message().1️⃣
        """
    assertCompletions(.insertions, matching: .methods) {
        source
    } matches: {
        "send(to: <#String#>)"
    }
    assertCompletions(.documentation, matching: .methods) {
        source
    } matches: {
        "send(to:) // Sends the message."
    }
}
```

A missing summary appears as `(no summary)`. Inspect `Completion.insertion` for the raw template, including hidden type metadata, and `Completion.documentation` for the original summary.

## Check the first suggestions

Give `limit` a positive value to preserve SourceKit order at each cursor. This example checks the first fuzzy match for `fu`.

```swift
@Test func firstKeywordSuggestion() {
    assertCompletions(prefix: .fuzzy, limit: 1) {
        "fu1️⃣"
    } matches: {
        "func"
    }
}
```

Filtering and duplicate removal happen before the limit, so two overloads count as one entry with `.names`. Without a limit, snapshots keep their usual alphabetical order. SourceKit’s ordering can vary by toolchain and Xcode can reorder suggestions.

## Test an imported library

Pass `imports` to write the snippet from a client’s perspective. This example uses [Swift Graphs](https://github.com/tevelee/swift-graphs) with all traits enabled. A client choosing a minimum spanning tree algorithm should see Borůvka, Kruskal and Prim. If Dijkstra appears here, the snapshot catches it.

```swift
@Test func spanningTreeStrategies() {
    assertCompletions(imports: ["Graphs"], matching: \.isStaticMethod) {
        """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.minimumSpanningTree(using: .1️⃣)
        }
        """
    } matches: {
        """
        boruvka
        kruskal
        prim
        """
    }
}
```

To check everything the library adds to a value, put the cursor at `graph.1️⃣` and use `matching: { $0.module == "Graphs" }`. This excludes suggestions from the Swift standard library.

## Find conflicting declarations

Two protocol extensions can offer the same suggestion. With `origins: .conflicts`, the snapshot names the scopes behind it. For example, Swift Graphs offers two ways to construct `dijkstra(weight:)` for a shortest paths query.

```swift
@Test func dijkstraFactories() {
    assertCompletions(.labels, origins: .conflicts, imports: ["Graphs"], matching: { $0.baseName == "dijkstra" }) {
        """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.shortestPaths(from: 0, using: .1️⃣)
        }
        """
    } matches: {
        "dijkstra(weight:) // AllShortestPathsAlgorithm (Graphs), SingleSourceShortestPathAlgorithm (Graphs)"
    }
}
```

With `.names`, conflicts share a base name. With `.labels` or `.signatures`, they share a name and argument labels. Use `.signatures` to see the declaration beside each distinct signature. The comparison runs after filtering, independently for each cursor. Overloads from a single scope stay unannotated in conflict mode.

Choose `.always` to show all available origins or `.never` (the default) to omit them. The comments are part of the snapshot, so a change in declaring protocol can fail the test.

For custom checks, inspect `Completion.declaringType` and `Completion.module`. SourceKit may omit a declaration identifier. When the enclosing type or protocol cannot be recovered, the snapshot uses the module if available and otherwise omits the comment. The displayed result type can differ from the declaring type.

## Choose your own placeholders

Set `placeholders` to replace the numbered emoji. Use a single character for a short query or name each position to make a longer snapshot easier to read.

```swift
let items = try completions(in: "let value: Double = .|", placeholders: ["|"])
```

```swift
@Test func directionsAndVehicles() {
    assertCompletions(placeholders: ["<direction>", "<vehicle>"], matching: \.isEnumCase) {
        """
        enum Direction { case north, south }
        enum Vehicle { case bike, train }
        let heading: Direction = .<direction>
        let vehicle: Vehicle = .<vehicle>
        """
    } matches: {
        """
        <direction>
        north
        south

        <vehicle>
        bike
        train
        """
    }
}
```

Use `@Suite(.completion(placeholders: ["|"]))` to share a convention across tests. The innermost explicit list wins. Pass `defaultCompletionPlaceholders` to restore the numbered emoji or `defaultCompletionPlaceholders + ["|"]` to accept either spelling.

Choose distinct, nonempty single-line strings that stand out from your code. Placeholders match literally, and the longest match wins when one is a prefix of another. Each placeholder can appear once in code. The list may include unused placeholders.

## Share test settings

Set defaults for a suite with `.completion`. Individual tests and nested suites inherit them. Use `.main` (the default) for top-level expressions and `.library` for declarations.

```swift
@Suite(.completion(mode: .library, format: .labels, imports: ["Graphs"], record: .never))
struct Algorithms {
    @Test func topologicalSort() {
        assertCompletions(matching: \.isStaticMethod) {
            """
            func client(_ graph: WeightedGraph<Int, UInt>) {
                _ = graph.topologicalSort(using: .1️⃣)
            }
            """
        } matches: {
            """
            dfs()
            kahn()
            """
        }
    }
}
```

You can also configure a single test with `@Test(.completion(...))` or wrap a synchronous or asynchronous operation in `withCompletionTesting`. Imports and flags accumulate. The innermost explicit mode, format, origin setting, prefix setting, placeholder list or recording policy wins.

```swift
let choices = try withCompletionTesting(flags: [.languageMode(.v6), .define("EXPERIMENTAL")]) {
    try completions(in: """
        enum Style {
            case plain
            #if EXPERIMENTAL
            case vivid
            #endif
        }
        let style: Style = .1️⃣
        """)
}
```

Flags apply to the snippet. To change the API of an imported module, build that module with the desired settings. [Configuring completion tests](Sources/CompletionTesting/CompletionTesting.docc/Configuration.md) covers search paths, macros and recording policies.

## What a snapshot guarantees

Each query removes the active cursor and any detected prefix, writes a temporary Swift file and sends the UTF-8 byte offset to SourceKit. Missing or duplicate cursors, SourceKit errors and empty unfiltered responses fail the assertion. If the prefix or predicate excludes every suggestion at a valid completion point, the snapshot contains `(none)`.

SourceKit can suggest a declaration even when the completed expression fails to type-check. Xcode can also filter and reorder suggestions. Pin your toolchain when comparing exact output. Use [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing) for compiler diagnostics.

## Upgrading

### From 0.4.0

Existing snapshots keep their default ordering and formats. If you switch exhaustively over `CompletionFormat`, handle the new `.insertions` and `.documentation` cases.

### From 0.3.0

Partial names now filter suggestions. To keep the original cursor position for an entire suite, use `@Suite(.completion(prefix: .disabled))`.

### From 0.2.0

- To keep the previous default, pass `.labels` or use `@Suite(.completion(format: .labels))`.
- Replace `#^HERE^#` with `1️⃣` or pass `placeholders: ["#^HERE^#"]` to keep existing snippets.

## Credits

The recorder and diffs come from [Point-Free’s InlineSnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing). Compiler flags and module discovery adapt code from [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing) under its [MIT license](LICENSE-Point-Free). Completion requests use the toolchain’s [SourceKit C API](https://github.com/swiftlang/swift/blob/main/tools/SourceKit/tools/sourcekitd/include/sourcekitd/sourcekitd.h).
