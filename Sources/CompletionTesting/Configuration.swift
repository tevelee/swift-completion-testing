import InlineSnapshotTesting
import Testing

/// How the Swift compiler should interpret the client snippet.
public enum CompletionMode: Sendable {
    /// Allow executable statements at file scope.
    case main
    /// Interpret the snippet as a library source file.
    case library

    var arguments: [String] { self == .library ? ["-parse-as-library"] : [] }
}

/// How to interpret a partial Swift identifier immediately before a cursor.
public enum CompletionPrefix: Sendable {
    /// Keep names beginning with the typed text, respecting case. This is the default.
    case literal
    /// Ask SourceKit to match the typed text and rank its suggestions.
    case fuzzy
    /// Leave the text in the source and query exactly at the cursor.
    case disabled
}

/// Choose whether to write inline snapshots. Supports `.missing`, `.all`, `.failed` and `.never`.
public typealias CompletionRecording = SnapshotTestingConfiguration.Record

/// The numbered cursors recognized by default. Pass this list to restore or extend the defaults.
public let defaultCompletionPlaceholders = ["1️⃣", "2️⃣", "3️⃣", "4️⃣", "5️⃣", "6️⃣", "7️⃣", "8️⃣", "9️⃣", "0️⃣"]

struct Configuration: Sendable {
    @TaskLocal static var current = Configuration()

    var mode: CompletionMode = .main
    var format: CompletionFormat = .names
    var origins: CompletionOrigins = .never
    var prefix: CompletionPrefix = .literal
    var placeholders: [String] = defaultCompletionPlaceholders
    var imports: [String] = []
    var flags: [CompletionFlag] = []
    var record: CompletionRecording?

    func appending(
        mode: CompletionMode?, format: CompletionFormat?, origins: CompletionOrigins?,
        prefix: CompletionPrefix?, placeholders: [String]?, imports: [String],
        flags: [CompletionFlag], record: CompletionRecording?
    ) -> Self {
        Self(
            mode: mode ?? self.mode, format: format ?? self.format, origins: origins ?? self.origins,
            prefix: prefix ?? self.prefix, placeholders: placeholders ?? self.placeholders,
            imports: self.imports + imports, flags: self.flags + flags, record: record ?? self.record
        )
    }
}

/// Configure all completion queries in a scope. Imports and flags accumulate. Placeholders replace the inherited list.
public func withCompletionTesting<T>(
    mode: CompletionMode? = nil,
    format: CompletionFormat? = nil,
    origins: CompletionOrigins? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    record: CompletionRecording? = nil,
    operation: () throws -> T
) rethrows -> T {
    let config = Configuration.current.appending(
        mode: mode, format: format, origins: origins, prefix: prefix, placeholders: placeholders, imports: imports,
        flags: flags,
        record: record)
    return try Configuration.$current.withValue(config, operation: operation)
}

/// Configure completion queries across suspension points and child tasks.
public func withCompletionTesting<T>(
    mode: CompletionMode? = nil,
    format: CompletionFormat? = nil,
    origins: CompletionOrigins? = nil,
    prefix: CompletionPrefix? = nil,
    placeholders: [String]? = nil,
    imports: [String] = [],
    flags: [CompletionFlag] = [],
    record: CompletionRecording? = nil,
    isolation: isolated (any Actor)? = #isolation,
    operation: () async throws -> T
) async rethrows -> T {
    let config = Configuration.current.appending(
        mode: mode, format: format, origins: origins, prefix: prefix, placeholders: placeholders, imports: imports,
        flags: flags,
        record: record)
    return try await Configuration.$current.withValue(config, operation: operation, isolation: isolation)
}

extension Trait where Self == CompletionTrait {
    /// Configure individual tests or an entire suite, including its nested suites.
    public static func completion(
        mode: CompletionMode? = nil,
        format: CompletionFormat? = nil,
        origins: CompletionOrigins? = nil,
        prefix: CompletionPrefix? = nil,
        placeholders: [String]? = nil,
        imports: [String] = [],
        flags: [CompletionFlag] = [],
        record: CompletionRecording? = nil
    ) -> Self {
        CompletionTrait(
            mode: mode, format: format, origins: origins, prefix: prefix, placeholders: placeholders, imports: imports,
            flags: flags,
            record: record)
    }
}

/// A recursive Swift Testing trait. Use `.completion(...)` on a suite or test.
public struct CompletionTrait: SuiteTrait, TestTrait, TestScoping {
    public let isRecursive = true
    let mode: CompletionMode?
    let format: CompletionFormat?
    let origins: CompletionOrigins?
    let prefix: CompletionPrefix?
    let placeholders: [String]?
    let imports: [String]
    let flags: [CompletionFlag]
    let record: CompletionRecording?

    public func provideScope(
        for test: Test, testCase: Test.Case?, performing function: () async throws -> Void
    ) async throws {
        try await withCompletionTesting(
            mode: mode, format: format, origins: origins, prefix: prefix, placeholders: placeholders, imports: imports,
            flags: flags,
            record: record
        ) {
            try await function()
        }
    }
}
