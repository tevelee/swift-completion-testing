import InlineSnapshotTesting

/// Compiler settings for one side of a completion comparison. Imports and flags
/// extend shared settings. Use separate import paths to compare prebuilt modules.
public struct CompletionEnvironment: Sendable {
    public var mode: CompletionMode?
    public var imports: [String]
    public var flags: [CompletionFlag]

    public init(mode: CompletionMode? = nil, imports: [String] = [], flags: [CompletionFlag] = []) {
        self.mode = mode
        self.imports = imports
        self.flags = flags
    }
}

/// Compare two cursors in source order. The snapshot contains only removed and added lines.
/// Supply either environment to compare one cursor across two builds instead.
/// The omitted side uses the shared settings.
/// Filtering, formatting and origin annotations apply independently to each side.
public func assertCompletionDifference(
    _ format: CompletionFormat? = nil,
    from: CompletionEnvironment? = nil,
    to: CompletionEnvironment? = nil,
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
        let snippet = source()
        func inputs(_ environment: CompletionEnvironment) throws -> [CompletionInput] {
            try CompletionInput.parse(
                snippet, imports: config.imports + imports + environment.imports, prefix: prefix ?? config.prefix,
                placeholders: placeholders ?? config.placeholders)
        }
        func lines(_ input: CompletionInput, in environment: CompletionEnvironment) throws -> Set<String> {
            let results = try query(
                input, mode: environment.mode ?? mode ?? config.mode, flags: config.flags + flags + environment.flags,
                requireResults: true)
            return Set((origins ?? config.origins).lines(for: results.filter(include), format: format ?? config.format))
        }
        let before: Set<String>
        let after: Set<String>
        if from != nil || to != nil {
            func suggestions(in environment: CompletionEnvironment) throws -> Set<String> {
                let positions = try inputs(environment)
                guard positions.count == 1 else {
                    throw CompletionError("A comparison between environments requires one cursor.")
                }
                return try lines(positions[0], in: environment)
            }
            before = try suggestions(in: from ?? .init())
            after = try suggestions(in: to ?? .init())
        } else {
            let shared = CompletionEnvironment()
            let positions = try inputs(shared)
            guard positions.count == 2 else {
                throw CompletionError("A completion difference requires two cursors in source order.")
            }
            before = try lines(positions[0], in: shared)
            after = try lines(positions[1], in: shared)
        }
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
    from: CompletionEnvironment? = nil,
    to: CompletionEnvironment? = nil,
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
        format, from: from, to: to, origins: origins, mode: mode, prefix: prefix, placeholders: placeholders,
        imports: imports, flags: flags, matching: filter.callAsFunction, message: message(), record: record, of: source,
        matches: expected, fileID: fileID, file: file, function: function, line: line, column: column)
}
