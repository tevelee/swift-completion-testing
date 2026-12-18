import Foundation
import SwiftParser
import SwiftSyntax

/// A single SourceKit request. The offset counts bytes in the fully prepared file.
struct CompletionInput {
    let marker: String
    let source: String
    let offset: Int
    let prefix: String
    let matching: CompletionPrefix

    static func parse(
        _ source: String, imports: [String], prefix matching: CompletionPrefix = .literal,
        placeholders: [String] = defaultCompletionPlaceholders
    ) throws -> [Self] {
        let preamble = imports.map { "import \($0)\n" }.joined()
        let cursors = try cursors(in: source, placeholders: placeholders, detectPrefix: matching != .disabled)

        // Keep the surrounding calls parseable while completing each position independently.
        return cursors.map { selected in
            var client = preamble
            var start = source.startIndex
            var offset = 0
            for cursor in cursors {
                client += source[start..<cursor.range.lowerBound]
                if cursor.range == selected.range {
                    offset = client.utf8.count
                } else {
                    client += "<#suggestion#>"
                }
                start = cursor.range.upperBound
            }
            client += source[start...]
            return Self(
                marker: selected.label, source: client, offset: offset, prefix: selected.prefix, matching: matching)
        }
    }

    private struct Cursor {
        let range: Range<String.Index>
        let label: String
        let position: AbsolutePosition
        var prefix = ""
    }

    private static let alternateKeycaps: [String: String] = {
        var variants: [String: String] = [:]
        for digit in 0...9 {
            let emoji = "\(digit)\u{FE0F}\u{20E3}"
            let plain = "\(digit)\u{20E3}"
            variants[emoji] = plain
            variants[plain] = emoji
        }
        return variants
    }()

    private static func spellings(for placeholders: [String]) throws -> [String: String] {
        guard !placeholders.isEmpty else { throw CompletionError("Provide at least one placeholder.") }

        var spellings: [String: String] = [:]
        for label in placeholders {
            guard !label.allSatisfy(\.isWhitespace), !label.contains(where: \.isNewline) else {
                throw CompletionError("Use a nonempty, single-line placeholder.")
            }
            guard spellings[label] == nil else {
                throw CompletionError("Placeholder \(label) is configured twice.")
            }
            spellings[label] = label
            // Keyboards can omit the emoji presentation selector.
            if let alternate = alternateKeycaps[label] {
                spellings[alternate] = label
            }
        }
        return spellings
    }

    private static func locateCandidates(in source: String, spellings: [String: String]) -> (String, [Cursor]) {
        // Match literal strings, taking the longest match when a pair shares a prefix.
        // Mask before parsing so even a marker like /*here*/ is a token at a code position.
        let patterns = Dictionary(grouping: spellings.sorted { $0.key.count > $1.key.count }) {
            $0.key[$0.key.startIndex]
        }
        var masked = ""
        var candidates: [Cursor] = []
        var index = source.startIndex
        var start = index
        while index < source.endIndex {
            guard let (spelling, label) = patterns[source[index]]?.first(where: { source[index...].hasPrefix($0.key) })
            else {
                source.formIndex(after: &index)
                continue
            }
            masked += source[start..<index]
            let end = source.index(index, offsetBy: spelling.count)
            candidates.append(
                Cursor(range: index..<end, label: label, position: AbsolutePosition(utf8Offset: masked.utf8.count)))
            masked += "__cursor__"
            index = end
            start = end
        }
        masked += source[start...]
        return (masked, candidates)
    }

    private static func cursors(in source: String, placeholders: [String], detectPrefix: Bool) throws -> [Cursor] {
        let (masked, candidates) = try locateCandidates(in: source, spellings: spellings(for: placeholders))
        let tree = Parser.parse(source: masked)
        var seen: Set<String> = []
        var lastPosition: AbsolutePosition?
        let cursors = try candidates.compactMap { cursor -> Cursor? in
            // Comments are trivia. A placeholder inside a string or regex is sample data.
            guard let token = tree.token(at: cursor.position),
                token.positionAfterSkippingLeadingTrivia <= cursor.position,
                cursor.position < token.endPositionBeforeTrailingTrivia
            else { return nil }
            switch token.tokenKind {
            case .stringSegment, .regexLiteralPattern: return nil
            default: break
            }
            guard seen.insert(cursor.label).inserted else {
                throw CompletionError(
                    "Cursor \(cursor.label) appears twice. Use a different placeholder for each position.")
            }
            guard detectPrefix else { return cursor }
            // The mask joins a partial word into one Swift token. Query at the start of
            // that token, preserving punctuation such as ".", "@" and argument delimiters.
            let start = token.positionAfterSkippingLeadingTrivia
            if let lastPosition, lastPosition >= start {
                throw CompletionError("Use only one cursor per identifier.")
            }
            lastPosition = cursor.position
            guard case .identifier = token.tokenKind, start < cursor.position else { return cursor }
            let count = cursor.position.utf8Offset - start.utf8Offset
            let lower = source.utf8.index(cursor.range.lowerBound, offsetBy: -count)
            return Cursor(
                range: lower..<cursor.range.upperBound, label: cursor.label, position: cursor.position,
                prefix: String(source[lower..<cursor.range.lowerBound]))
        }
        guard !cursors.isEmpty else {
            throw CompletionError("Expected a completion placeholder such as \(placeholders[0]).")
        }
        return cursors
    }
}
