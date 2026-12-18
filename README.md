# CompletionTesting

Test the choices a Swift developer sees after typing a dot. Place `1️⃣` where you want to invoke completion, then snapshot the suggestions from SourceKit.

```swift
import CompletionTesting
import Testing

@Test func spanningTreeStrategies() {
    assertCompletions(.names, imports: ["Graphs"], matching: \.isStaticMethod) {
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

This example uses Swift Graphs with all traits enabled. A change that exposes Dijkstra at this call site produces a small diff.

```diff
 boruvka
+dijkstra
 kruskal
 prim
```

## Getting started

Use Swift 6.2 or newer on a macOS or Linux host with SourceKit installed. Add the package to your manifest and its product to your test target. Keep your library under test as a dependency of that target too.

```swift
.package(url: "https://github.com/tevelee/swift-completion-testing.git", from: "0.3.0")
```

```swift
.product(name: "CompletionTesting", package: "swift-completion-testing")
```

Start with just the source snippet. The default format is `.names`, which lists each distinct base name once.

```swift
@Test func defaultFormatCollapsesOverloads() {
    assertCompletions {
        """
        struct Search {
            static func shortest() -> Self { Self() }
            static func shortest(limit: Int) -> Self { Self() }
        }
        let search: Search = .1️⃣
        """
    }
}
```

Run `swift test`. The first run records a `matches` closure in the test file and reports a failure. Here the snapshot contains `init` and `shortest`. Review the recorded choices, then rerun the test. Use `record: .never` in CI to prevent writes and `record: .all` to refresh a snapshot deliberately.

## Checking several positions

Give each cursor a different number. A single cursor produces a plain list. With two or more, the recorder groups the suggestions by cursor in source order. The input is an ordinary Swift string, so you can keep using your existing snippet helpers.

```swift
@Test func strategies() {
    assertCompletions(.names, imports: ["Graphs"], matching: \.isStaticMethod) {
        """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.minimumSpanningTree(using: .1️⃣)
            _ = graph.topologicalSort(using: .2️⃣)
        }
        """
    } matches: {
        """
        1️⃣
        boruvka
        kruskal
        prim

        2️⃣
        dfs
        kahn
        """
    }
}
```

Use digit keycaps `0️⃣` through `9️⃣` in code. Keycaps inside comments, string text and regex literals stay intact. For each query, the other positions become editor placeholders. Use separate snippets when one position needs a concrete choice at another.

Use a single cursor with `completions(in:)` to inspect the raw results.

## Choosing your own placeholders

Set `placeholders` to replace the numbered emoji. A single placeholder works with any ordinary string helper.

```swift
let items = try completions(in: "let value: Double = .|", placeholders: ["|"])
```

With multiple positions, the strings you choose also label the recorded sections.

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

When upgrading from 0.2.0, replace `#^HERE^#` with `1️⃣` or pass `placeholders: ["#^HERE^#"]` to keep existing snippets.

## Choosing the level of detail

The default comparison sorts and deduplicates entries after filtering. To keep the argument labels in snapshots recorded with the 0.2.0 default, pass `.labels` or use `@Suite(.completion(format: .labels))`.

| Format | Example | Catches |
| --- | --- | --- |
| `.names` (default) | `shortest` | A new or missing operation |
| `.labels` | `shortest(limit:)` | A change to argument labels |
| `.signatures` | `shortest(limit: Int) → Route` | Changes in the displayed parameter and result types |

Use `matching: \.isStaticMethod` for static factories or `matching: \.isEnumCase` for cases. A custom predicate such as `matching: { $0.module == "MyLibrary" }` can narrow other contexts. The unfiltered results can include associated types, operators, and instance methods.

Use `.signatures` when two overloads share the same labels. For example, `.labels` records one line for `limited(to:)`, while `.signatures` keeps both parameter types.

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

For individual checks, `completions(in:mode:placeholders:imports:flags:)` returns the original order and preserves overloads.

```swift
@Test func noRouteFactories() throws {
    let source = """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.minimumSpanningTree(using: .1️⃣)
        }
        """
    let choices = try completions(in: source, imports: ["Graphs"]).filter(\.isStaticMethod)
    #expect(choices.contains { $0.baseName == "prim" })
    #expect(!choices.contains { $0.baseName == "dijkstra" })
}
```

## Finding the declaration behind a suggestion

Use `origins: .conflicts` when different protocols contribute the same suggestion. The snapshot keeps the format you chose and adds a comment to the affected entries. For example, two protocol extensions in Swift Graphs offer `dijkstra(weight:)` at this call site.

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

With `.names`, conflicts share a base name. With `.labels` or `.signatures`, they share a name and argument labels. The latter preserves separate signatures and shows the declaration beside each one. The comparison runs after filtering, independently for each cursor. Overloads from a single scope stay unannotated in conflict mode.

Choose `.always` to show all available origins or `.never` (the default) to omit them. You can also set `@Suite(.completion(origins: .conflicts))`. The comments are part of the snapshot, so a change in declaring protocol can fail the test.

For custom checks, inspect `Completion.declaringType` and `Completion.module`. SourceKit may omit a declaration identifier. When the enclosing type or protocol cannot be recovered, the snapshot uses the module if available and otherwise omits the comment. The displayed result type can differ from the declaring type.

## Sharing test settings

Set defaults for a suite with `.completion`. Individual tests and nested suites inherit them. Use `.main` (the default) for top-level expressions and `.library` for declarations.

```swift
@Suite(.completion(mode: .library, format: .names, imports: ["Graphs"], record: .never))
struct Algorithms {
    @Test func spanningTrees() {
        assertCompletions(matching: \.isStaticMethod) {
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
}
```

You can also configure a single test with `@Test(.completion(...))` or wrap a synchronous or asynchronous operation in `withCompletionTesting`. Imports and flags accumulate. The innermost explicit mode, format, origin setting, placeholder list or recording policy wins.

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

Each query removes the active cursor, writes a temporary Swift file and sends the UTF-8 byte offset to SourceKit. Missing or duplicate cursors, SourceKit errors and completely empty responses fail the assertion. If the predicate excludes every suggestion, the snapshot contains `(none)`.

SourceKit can suggest a declaration even when the completed expression fails to type-check. Xcode can also filter and reorder suggestions. Pin your toolchain when comparing exact output. Use [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing) for compiler diagnostics.

## Credits

The recorder and diffs come from [Point-Free’s InlineSnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing). Compiler flags and module discovery adapt code from [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing) under its [MIT license](LICENSE-Point-Free). Completion requests use the toolchain’s [SourceKit C API](https://github.com/swiftlang/swift/blob/main/tools/SourceKit/tools/sourcekitd/include/sourcekitd/sourcekitd.h).
