# ``CompletionTesting``

Check which Swift declarations appear at a particular point in client code.

## Overview

Put `#^HERE^#` where a developer would invoke code completion. Omit the `matches` closure to let the first test run write a snapshot. Review the suggestions and run the test again.

```swift
import CompletionTesting
import Testing

@Test func directions() {
    assertCompletions(matching: \.isEnumCase) {
        """
        enum Direction { case north, south }
        let heading: Direction = .#^HERE^#
        """
    } matches: {
        """
        north
        south
        """
    }
}
```

Snapshots sort and deduplicate the selected entries. Query the raw results if order or overload counts matter. Xcode can apply additional filters to SourceKit results.

## Topics

### Checking suggestions

- ``assertCompletions``
- ``completions(in:mode:imports:flags:)``
- ``Completion``
- ``CompletionFormat``

### Sharing settings

- <doc:Configuration>
- ``CompletionTrait``
- ``CompletionMode``
- ``CompletionFlag``
- ``CompletionRecording``
