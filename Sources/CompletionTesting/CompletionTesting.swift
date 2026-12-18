import Foundation
import InlineSnapshotTesting

/// A suggestion returned by the host Swift toolchain, before sorting or filtering.
public struct Completion: Decodable, Sendable {
    /// SourceKit's name with argument labels, such as `prim(weight:)`.
    public let name: String
    /// The displayed signature, including parameter types when provided.
    public let signature: String
    /// SourceKit's insertion text, including the original typed editor placeholders.
    public let insertion: String?
    /// The brief documentation summary, when SourceKit supplies one.
    public let documentation: String?
    /// The SourceKit declaration kind identifier.
    public let kind: String
    public let module: String?
    public let typeName: String?
    /// The enclosing Swift type or protocol, including any enclosing types, when available.
    public internal(set) var declaringType: String?
    let associatedUSRs: String?

    private enum CodingKeys: String, CodingKey {
        case name = "key.name"
        case signature = "key.description"
        case insertion = "key.sourcetext"
        case documentation = "key.doc.brief"
        case kind = "key.kind"
        case module = "key.modulename"
        case typeName = "key.typename"
        case associatedUSRs = "key.associated_usrs"
    }

    /// The name without argument labels, useful when overloads represent one choice.
    public var baseName: String {
        String(name.prefix { $0 != "(" })
    }

    /// Includes class methods and static protocol factories.
    public var isStaticMethod: Bool {
        kind == "source.lang.swift.decl.function.method.class"
            || kind == "source.lang.swift.decl.function.method.static"
    }

    public var isEnumCase: Bool { kind == "source.lang.swift.decl.enumelement" }
}

/// Queries SourceKit at one cursor. Use `1️⃣` by default, or pass
/// `placeholders: ["|"]` to select a custom cursor.
/// A partial word such as `fu1️⃣` selects names beginning with that text.
/// Use `prefix: .fuzzy` for SourceKit matching or `.disabled` to leave partial words intact.
/// Preserves SourceKit’s order and overloads. Use ``assertCompletions`` for several cursors.
public func completions(
    in source: String,
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    matching filter: CompletionFilter = .all
) throws -> [Completion] {
    let config = Configuration.current
    let inputs = try CompletionInput.parse(
        source, imports: config.imports + imports, prefix: prefix ?? config.prefix,
        placeholders: placeholders ?? config.placeholders)
    guard inputs.count == 1, let input = inputs.first else {
        throw CompletionError("completions(in:) requires one cursor. Use assertCompletions for multiple cursors.")
    }
    return try query(input, mode: mode ?? config.mode, flags: config.flags + flags).filter(filter.callAsFunction)
}

/// The amount of detail to keep in an inline completion snapshot.
public enum CompletionFormat: Sendable {
    /// One entry per base name, such as `prim`. This is the default.
    case names
    /// Keep argument labels, such as `prim(weight:)`.
    case labels
    /// Keep SourceKit's full displayed signatures and result types.
    case signatures
    /// Show the text SourceKit would insert, with readable editor placeholders.
    case insertions
    /// Include the brief documentation summary beside each suggestion's name.
    case documentation

    func render(_ completion: Completion) -> String {
        switch self {
        case .names: return completion.baseName
        case .labels: return completion.name
        case .insertions:
            guard let text = completion.insertion else { return completion.name + " // (no insertion)" }
            // Typed placeholders can also carry hidden type and expansion fields.
            return text.replacing(/<#T##(.*?)(?:##.*?)?#>/) { "<#\($0.1)#>" }
        case .documentation:
            let brief = completion.documentation?.split(whereSeparator: \.isNewline).joined(separator: " ") ?? ""
            return completion.name + " // " + (brief.isEmpty ? "(no summary)" : brief)
        case .signatures:
            guard let type = completion.typeName, !type.isEmpty else { return completion.signature }
            return "\(completion.signature) → \(type)"
        }
    }
}

/// Records or checks sorted, unique suggestions at one or more cursors.
///
/// By default, overloads share one entry per base name. Pass `.labels` or `.signatures`
/// to include more detail, or set a format on the enclosing suite.
///
/// Place `1️⃣` at a completion point. Add `2️⃣`, `3️⃣` and so on to check other
/// positions in the same snippet. Each cursor gets its own section in source order.
/// Type a partial name before a cursor to select suggestions with that prefix.
/// Choose `prefix: .fuzzy` to use SourceKit's matching before the `matching` predicate.
/// Pass a positive limit to keep the first distinct lines in SourceKit order at each cursor.
/// Pass `origins: .conflicts` to annotate suggestions from competing declarations.
/// Set `placeholders: ["<tree>", "<route>"]` to replace the inherited cursors.
/// Extend ``defaultCompletionPlaceholders`` to keep the numbered cursors alongside custom ones.
///
/// Omit `matches` on the first run to record the expected suggestions. Use
/// `matching: \.isStaticMethod` for contextual factories. Pass `record: .never`
/// to prevent edits, or `record: .all` to refresh a snapshot.
public func assertCompletions(
    _ format: CompletionFormat? = nil,
    origins: CompletionOrigins? = nil,
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    limit: Int? = nil,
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
        if let limit, limit <= 0 { throw CompletionError("The completion limit must be positive.") }
        let config = Configuration.current
        let inputs = try CompletionInput.parse(
            source(), imports: config.imports + imports, prefix: prefix ?? config.prefix,
            placeholders: placeholders ?? config.placeholders)
        return try inputs.map { input in
            let results = try query(
                input, mode: mode ?? config.mode, flags: config.flags + flags, requireResults: true)
            let lines = (origins ?? config.origins).lines(
                for: results.filter(include), format: format ?? config.format, limit: limit)
            let body = lines.isEmpty ? "(none)" : lines.joined(separator: "\n")
            return inputs.count == 1 ? body : "\(input.marker)\n\(body)"
        }.joined(separator: "\n\n")
    }
    assertInlineSnapshot(
        of: try snapshot(),
        as: .lines,
        message: message(),
        record: record ?? Configuration.current.record,
        syntaxDescriptor: InlineSnapshotSyntaxDescriptor(trailingClosureLabel: "matches", trailingClosureOffset: 1),
        matches: expected,
        fileID: fileID, file: file, function: function, line: line, column: column
    )
}

/// Select suggestions with a reusable completion filter.
public func assertCompletions(
    _ format: CompletionFormat? = nil,
    origins: CompletionOrigins? = nil,
    mode: CompletionMode? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    limit: Int? = nil,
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
    assertCompletions(
        format, origins: origins, mode: mode, prefix: prefix, placeholders: placeholders, imports: imports,
        flags: flags, limit: limit, matching: filter.callAsFunction, message: message(), record: record, of: source,
        matches: expected, fileID: fileID, file: file, function: function, line: line, column: column)
}
