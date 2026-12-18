import InlineSnapshotTesting

/// Compare two cursors in source order. The snapshot contains only removed and added lines.
/// Filtering, formatting and origin annotations apply independently to each side.
public func assertCompletionDifference(
    _ format: CompletionFormat? = nil,
    origins: CompletionOrigins? = nil,
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    matching include: (Completion) -> Bool = { _ in true },
    message: @autoclosure () -> String = "",
    record: CompletionRecording? = nil,
    of source: () -> String,
    matches expected: (() -> String)? = nil,
    fileID: StaticString = #fileID,
    file: StaticString = #filePath,
    function: StaticString = #function,
    line: UInt = #line,
    column: UInt = #column
) {
    func snapshot() throws -> String {
        let config = Configuration.current
        let inputs = try CompletionInput.parse(
            source(), imports: config.imports + imports, prefix: prefix ?? config.prefix,
            placeholders: placeholders ?? config.placeholders)
        guard inputs.count == 2 else {
            throw CompletionError("A completion difference requires two cursors in source order.")
        }
        func lines(_ input: CompletionInput) throws -> Set<String> {
            let results = try query(input, mode: mode ?? config.mode, flags: config.flags + flags, requireResults: true)
            return Set((origins ?? config.origins).lines(for: results.filter(include), format: format ?? config.format))
        }
        let before = try lines(inputs[0])
        let after = try lines(inputs[1])
        let removed = before.subtracting(after).sorted().map { "- " + $0 }
        let added = after.subtracting(before).sorted().map { "+ " + $0 }
        return before == after ? "(no changes)" : (removed + added).joined(separator: "\n")
    }

    assertInlineSnapshot(
        of: try snapshot(), as: .lines, message: message(), record: record ?? Configuration.current.record,
        syntaxDescriptor: InlineSnapshotSyntaxDescriptor(trailingClosureLabel: "matches", trailingClosureOffset: 1),
        matches: expected, fileID: fileID, file: file, function: function, line: line, column: column
    )
}

/// Select suggestions with a reusable completion filter.
public func assertCompletionDifference(
    _ format: CompletionFormat? = nil,
    origins: CompletionOrigins? = nil,
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    matching filter: CompletionFilter,
    message: @autoclosure () -> String = "",
    record: CompletionRecording? = nil,
    of source: () -> String,
    matches expected: (() -> String)? = nil,
    fileID: StaticString = #fileID,
    file: StaticString = #filePath,
    function: StaticString = #function,
    line: UInt = #line,
    column: UInt = #column
) {
    assertCompletionDifference(
        format, origins: origins, mode: mode, prefix: prefix, placeholders: placeholders, imports: imports,
        flags: flags, matching: filter.callAsFunction, message: message(), record: record, of: source,
        matches: expected, fileID: fileID, file: file, function: function, line: line, column: column)
}
