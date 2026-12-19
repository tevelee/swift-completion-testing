# Configuring completion tests

Match the environment of the Swift client you want to test.

## Import a module

Add the product to the test target’s dependencies. Set `imports: ["MyLibrary"]` or write `import MyLibrary` in the snippet. Use a normal import when testing the public API.

The package searches the running test bundle’s build products for Swift modules, frameworks, C module maps and macro executables. It supports SwiftPM’s native and Swift Build layouts. If a custom build puts products elsewhere, pass explicit paths to the query.

```swift
let choices = try completions(
    in: "let vehicle: Vehicle = .1️⃣",
    imports: ["Transport"],
    flags: [.importPath(directory)]
)
```

Use a directory URL with `.frameworkPath` or `.headerSearchPath`, a file URL with `.moduleMap`, and an executable URL with `.loadPluginExecutable(_:module:)`. Each string literal in the flag list supplies one compiler argument. Use `.custom("-I", path)` for a computed string.

## Share settings

Scope defaults with `@Suite(.completion(...))`, `@Test(.completion(...))` or `withCompletionTesting`. Child tasks inherit the settings. Nested scopes append imports and flags and inherit any omitted format, origin setting, prefix setting, placeholder list, mode or recording policy. A query can override the mode to allow executable statements in a suite of library snippets.

```swift
@Suite(.completion(mode: .library, record: .never))
struct TransportTests {
    @Test(.completion(imports: ["Transport"]))
    func vehicles() throws {
        let items = try completions(in: "let vehicle: Vehicle = .1️⃣", mode: .main)
        #expect(items.contains { $0.baseName == "bicycle" })
    }
}
```

## Match partial names

Set `@Suite(.completion(prefix: .fuzzy))` to match abbreviations across a suite. Override a specific query with `prefix: .literal` for a case-sensitive prefix or `prefix: .disabled` to leave the word intact. The same setting works with `withCompletionTesting` and raw queries.

Each position uses the partial identifier directly before its cursor. Prefix matching runs before any custom predicate. An empty set of matches records `(none)` if SourceKit reported candidates at that position.

## Choose placeholders for a suite

```swift
@Suite(.completion(placeholders: ["|"]))
struct OptionsTests {
    @Test func choices() throws {
        let options = try completions(in: "let value: Double = .|")
        #expect(!options.isEmpty)
    }
}
```

An explicit `placeholders` argument replaces the inherited list. Use `placeholders: defaultCompletionPlaceholders` to restore the numbered emoji or `placeholders: defaultCompletionPlaceholders + ["|"]` to add a marker. Choose unique single-line strings. If two placeholders start at the same position, the longer one wins.

## Compare two builds of a module

Build the module in two separate directories, for example with different SwiftPM traits. Supply the directories containing the Swift modules. Keep the module being compared out of the shared search paths so each query loads its own build.

```swift
assertCompletionDifference(
    .signatures,
    from: .init(flags: [.importPath(basicModules)]),
    to: .init(flags: [.importPath(fullModules)]),
    imports: ["Transport"],
    matching: .enumCases
) {
    "let vehicle: Vehicle = .1️⃣"
} matches: {
    "+ ferry → Vehicle"
}
```

The snippet runs once per environment. Imports and flags append to shared settings. Each side can override the mode. A `.define` flag applies to declarations in the snippet. Package traits take effect when the dependency is built.

## Control recording

The default follows InlineSnapshotTesting. Choose an explicit policy when a suite needs to control file edits.

| Policy | When the recorder writes |
| --- | --- |
| `.missing` | A snapshot is absent. |
| `.failed` | A snapshot is absent or differs. |
| `.all` | Every run, including existing snapshots. |
| `.never` | Never. Use this in CI. |

Use `.names` for a list of operations, `.labels` to distinguish argument labels or `.signatures` to include displayed types. If a query fails unexpectedly, check the selected Swift toolchain, the module search path and the type context around the marker. SourceKit may return suggestions even when the snippet contains a diagnostic.
