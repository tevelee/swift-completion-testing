# CompletionTesting

Test the choices a Swift developer sees after typing a dot. Place `#^HERE^#` in a snippet of client code and snapshot the suggestions from SourceKit.

```swift
import CompletionTesting
import Testing

@Test func spanningTreeStrategies() {
    assertCompletions(.names, imports: ["Graphs"], matching: \.isStaticMethod) {
        """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.minimumSpanningTree(using: .#^HERE^#)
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

Add the local package to your manifest and its product to your test target. Keep your library under test as a dependency of that target too.

```swift
.package(path: "../swift-completion-testing")
```

```swift
.product(name: "CompletionTesting", package: "swift-completion-testing")
```

Start with a test that omits the `matches` closure.

```swift
@Test func directions() {
    assertCompletions(matching: \.isEnumCase) {
        """
        enum Direction { case north, south, east, west }
        let heading: Direction = .#^HERE^#
        """
    }
}
```

Run `swift test`. The first run records a `matches` closure in the test file and reports a failure. Review the recorded choices, then rerun the test. Use `record: .never` in CI to prevent writes and `record: .all` to refresh a snapshot deliberately.

## Choosing the level of detail

The default comparison sorts and deduplicates entries after filtering. Choose a format that reflects what your API promises.

| Format | Example | Catches |
| --- | --- | --- |
| `.names` | `shortest` | A new or missing operation |
| `.labels` (default) | `shortest(limit:)` | A change to argument labels |
| `.signatures` | `shortest(limit: Int) → Route` | Changes in the displayed parameter and result types |

Use `matching: \.isStaticMethod` for static factories or `matching: \.isEnumCase` for cases. A custom predicate such as `matching: { $0.module == "MyLibrary" }` can narrow other contexts. The unfiltered results can include associated types, operators, and instance methods.

For individual checks, `completions(in:imports:flags:)` returns the original order and preserves overloads.

```swift
@Test func noRouteFactories() throws {
    let source = """
        func client(_ graph: WeightedGraph<Int, UInt>) {
            _ = graph.minimumSpanningTree(using: .#^HERE^#)
        }
        """
    let choices = try completions(in: source, imports: ["Graphs"]).filter(\.isStaticMethod)
    #expect(choices.contains { $0.baseName == "prim" })
    #expect(!choices.contains { $0.baseName == "dijkstra" })
}
```

## Scope

- Run tests on the host. Tested with Swift 6.3.3 and SwiftPM on macOS. The Linux loader is experimental.
- The package locates the active toolchain and the test runner’s SwiftPM `Modules` directory. Pass additional compiler options through `flags`, for example `["-I", moduleDirectory, "-D", "EXPERIMENTAL"]`. Xcode build settings, C module maps, and macro plugins may need explicit flags.
- Each query writes an isolated temporary Swift file, removes the marker, and sends its UTF-8 byte offset to `source.request.codecomplete`. Inline snapshots fail on a missing or repeated marker, a SourceKit error, or a completely empty response. A filter that excludes every returned item renders `(none)`.
- SourceKit can suggest a declaration even when the completed expression fails to type-check. Xcode can also filter and reorder suggestions. Pin your toolchain when testing exact output. Use [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing) for compiler diagnostics.

The snapshot recorder and diff come from [Point-Free’s InlineSnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing). The completion query uses the toolchain’s [SourceKit C API](https://github.com/swiftlang/swift/blob/main/tools/SourceKit/tools/sourcekitd/include/sourcekitd/sourcekitd.h).
