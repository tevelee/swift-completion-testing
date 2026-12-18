import Foundation
import InlineSnapshotTesting

/// A suggestion returned by the host Swift toolchain, before sorting or filtering.
public struct Completion: Decodable, Sendable {
    /// SourceKit's name with argument labels, such as `prim(weight:)`.
    public let name: String
    /// The displayed signature, including parameter types when provided.
    public let signature: String
    /// SourceKit's declaration kind identifier.
    public let kind: String
    public let module: String?
    public let typeName: String?

    private enum CodingKeys: String, CodingKey {
        case name = "key.name"
        case signature = "key.description"
        case kind = "key.kind"
        case module = "key.modulename"
        case typeName = "key.typename"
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

/// Queries SourceKit at the single `#^HERE^#` marker. Preserves its order and overloads.
public func completions(
    in source: String,
    mode: CompletionMode? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = []
) throws -> [Completion] {
    let config = Configuration.current
    let client = ((config.imports + imports).map { "import " + $0 } + [source]).joined(separator: "\n")
    return try query(client, mode: mode ?? config.mode, flags: config.flags + flags)
}

/// The amount of detail to keep in an inline completion snapshot.
public enum CompletionFormat: Sendable {
    /// One entry per base name, such as `prim`.
    case names
    /// Keep argument labels, such as `prim(weight:)`.
    case labels
    /// Keep SourceKit's full displayed signatures and result types.
    case signatures

    func render(_ completion: Completion) -> String {
        switch self {
        case .names: return completion.baseName
        case .labels: return completion.name
        case .signatures:
            guard let type = completion.typeName, !type.isEmpty else { return completion.signature }
            return "\(completion.signature) → \(type)"
        }
    }
}

/// Records or checks a sorted inline snapshot of unique suggestions at `#^HERE^#`.
///
/// Omit `matches` on the first run to record the expected suggestions. Use
/// `matching: \.isStaticMethod` for contextual factories. Pass `record: .never`
/// to prevent edits, or `record: .all` to refresh a snapshot.
public func assertCompletions(
    _ format: CompletionFormat? = nil,
    mode: CompletionMode? = nil,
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
        let results = try completions(in: source(), mode: mode, imports: imports, flags: flags)
        guard !results.isEmpty else {
            throw CompletionError(
                "SourceKit returned no suggestions. Check imports, compiler flags and cursor placement.")
        }
        let lines = Set(results.filter(include).map((format ?? Configuration.current.format).render))
        return lines.isEmpty ? "(none)" : lines.sorted().joined(separator: "\n")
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
