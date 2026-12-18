import Testing

/// Fail if any matching suggestion is present at any cursor. Unrelated changes are ignored.
/// A failed query or invalid cursor fails the test, even when no suggestions matched.
public func assertNoCompletions(
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    matching include: (Completion) -> Bool,
    message: @autoclosure () -> String = "",
    sourceLocation: SourceLocation = #_sourceLocation,
    of source: () -> String
) {
    let config = Configuration.current
    do {
        let inputs = try CompletionInput.parse(
            source(), imports: config.imports + imports, prefix: prefix ?? config.prefix,
            placeholders: placeholders ?? config.placeholders)
        for input in inputs {
            let results = try query(input, mode: mode ?? config.mode, flags: config.flags + flags, requireResults: true)
            let unexpected = CompletionOrigins.always.lines(for: results.filter(include), format: .signatures)
            guard !unexpected.isEmpty else { continue }
            let lines = [message(), "Unexpected completions at \(input.marker)"] + unexpected
            Issue.record(
                Comment(rawValue: lines.filter { !$0.isEmpty }.joined(separator: "\n")), sourceLocation: sourceLocation)
        }
    } catch {
        Issue.record(error, sourceLocation: sourceLocation)
    }
}

/// Select suggestions with a reusable completion filter.
public func assertNoCompletions(
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    matching filter: CompletionFilter,
    message: @autoclosure () -> String = "",
    sourceLocation: SourceLocation = #_sourceLocation,
    of source: () -> String
) {
    assertNoCompletions(
        mode: mode, prefix: prefix, placeholders: placeholders, imports: imports, flags: flags,
        matching: filter.callAsFunction, message: message(), sourceLocation: sourceLocation, of: source)
}
