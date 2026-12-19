# ``CompletionTesting``

Check which Swift declarations appear at a particular point in client code.

## Overview

Put `1️⃣` where a developer would invoke code completion. The default `.names` format lists each base name once. Use `.labels` to distinguish argument labels or `.signatures` to include types. Omit the `matches` closure to let the first test run write a snapshot. Review the suggestions and run the test again.

```swift
import CompletionTesting
import Testing

@Test func defaultFormatCollapsesOverloads() {
    assertCompletions {
        """
        struct Search {
            static func shortest() -> Self { Self() }
            static func shortest(limit: Int) -> Self { Self() }
        }
        let search: Search = .1️⃣
        """
    } matches: {
        """
        init
        shortest
        """
    }
}
```

Add `2️⃣` or another unused digit keycap to query several positions. Each one gets a separate section in source order. The other cursors become editor placeholders during each query. Use independent expressions so that one cursor does not require the result of another. Keycaps in comments, string text and regex literals are ignored.

Use `placeholders: ["|"]` for a custom cursor, or `placeholders: ["<tree>", "<route>"]` for named positions. The snapshot uses your placeholders as section headings in source order. To accept a custom cursor alongside the numbered emoji, pass ``defaultCompletionPlaceholders`` plus your own list.

Write a partial identifier before the cursor to filter suggestions. For example, `fu1️⃣` offers the `func` keyword and `let value: Str1️⃣` includes `String`. Literal matching is case-sensitive. Pass `prefix: .fuzzy` to ask SourceKit to match abbreviations, or `prefix: .disabled` to keep the exact cursor offset. A bare cursor still queries the full context.

Raw queries accept only a single position.

Use `.insertions` to inspect editor placeholders and `.documentation` to compare brief summaries. Use ``CompletionFilter`` to select declarations by kind or origin. Pass `limit: 3` to check the first three distinct suggestions in SourceKit order.

Compare two positions with `assertCompletionDifference`. To compare a single position under two compiler configurations, pass a ``CompletionEnvironment`` to `from:` or `to:`. Use `assertNoCompletions` to forbid specific suggestions without snapshotting every option.

By default, snapshots sort and deduplicate the selected entries. Query the raw results if order or overload counts matter. Xcode can apply additional filters to SourceKit results.

Set `origins: .conflicts` to show the declaring types or protocols when different scopes offer the same suggestion. For example, `search(limit:) // Unweighted, Weighted` means that two declarations contributed to the recorded line. Choose `.always` for every available origin or `.never` to omit the comments. Inspect ``Completion/declaringType`` for the enclosing type of an individual suggestion.

## Topics

### Checking suggestions

- ``assertCompletions(_:origins:mode:prefix:placeholders:imports:flags:limit:matching:message:record:of:matches:fileID:file:function:line:column:)-5uva0``
- ``assertCompletions(_:origins:mode:prefix:placeholders:imports:flags:limit:matching:message:record:of:matches:fileID:file:function:line:column:)-6wd4o``
- ``completions(in:mode:prefix:placeholders:imports:flags:matching:)``
- ``Completion``
- ``CompletionFormat``
- ``CompletionFilter``
- ``CompletionEnvironment``
- ``assertCompletionDifference(_:from:to:origins:mode:prefix:placeholders:imports:flags:matching:message:record:of:matches:fileID:file:function:line:column:)-43xzc``
- ``assertCompletionDifference(_:from:to:origins:mode:prefix:placeholders:imports:flags:matching:message:record:of:matches:fileID:file:function:line:column:)-4or2o``
- ``assertNoCompletions(mode:prefix:placeholders:imports:flags:matching:message:sourceLocation:of:)-5oext``
- ``assertNoCompletions(mode:prefix:placeholders:imports:flags:matching:message:sourceLocation:of:)-86gm2``
- ``CompletionOrigins``
- ``CompletionPrefix``
- ``defaultCompletionPlaceholders``

### Sharing settings

- <doc:Configuration>
- ``CompletionTrait``
- ``CompletionMode``
- ``CompletionFlag``
- ``CompletionRecording``
