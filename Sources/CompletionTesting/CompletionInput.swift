import Foundation
import SwiftParser
import SwiftSyntax

/// A single SourceKit request. The offset counts bytes in the fully prepared file.
struct CompletionInput {
    let marker: String
    let source: String
    let offset: Int

    static func parse(_ source: String, imports: [String]) throws -> [Self] {
        let prefix = imports.map { "import \($0)\n" }.joined()
        let cursors = try numberedCursors(in: source)
        let legacy = "#^HERE^#"
        if let range = source.range(of: legacy) {
            guard cursors.isEmpty else {
                throw CompletionError("Use numbered cursors throughout the snippet, or use #^HERE^# on its own.")
            }
            guard !source[range.upperBound...].contains(legacy) else {
                throw CompletionError("Use distinct numbered cursors such as 1️⃣ and 2️⃣ for multiple positions.")
            }
            let before = prefix + source[..<range.lowerBound]
            return [Self(marker: legacy, source: before + source[range.upperBound...], offset: before.utf8.count)]
        }

        guard !cursors.isEmpty else {
            throw CompletionError("Place 1️⃣ or #^HERE^# at the completion point.")
        }

        // Keep the surrounding calls parseable while completing each position independently.
        return cursors.map { selected in
            var client = prefix
            var start = source.startIndex
            var offset = 0
            for cursor in cursors {
                client += source[start..<cursor.index]
                if cursor.index == selected.index {
                    offset = client.utf8.count
                } else {
                    client += "<#suggestion#>"
                }
                start = source.index(after: cursor.index)
            }
            client += source[start...]
            return Self(marker: String(selected.label), source: client, offset: offset)
        }
    }

    private static func numberedCursors(in source: String) throws -> [(index: String.Index, label: Character)] {
        guard source.unicodeScalars.contains("\u{20E3}") else { return [] }
        let tree = Parser.parse(source: source)
        var cursors: [(index: String.Index, label: Character)] = []
        for index in source.indices {
            let character = source[index]
            guard character.unicodeScalars.last == "\u{20E3}",
                let digit = character.unicodeScalars.first, ("0"..."9").contains(digit)
            else { continue }

            // Comments are trivia. A keycap inside a string or regex is sample data.
            let position = AbsolutePosition(utf8Offset: source[..<index].utf8.count)
            guard let token = tree.token(at: position),
                token.positionAfterSkippingLeadingTrivia <= position,
                position < token.endPositionBeforeTrailingTrivia
            else { continue }
            switch token.tokenKind {
            case .stringSegment, .regexLiteralPattern: continue
            default: break
            }

            // Keyboards can omit the emoji presentation selector.
            let label = Character("\(digit)\u{FE0F}\u{20E3}")
            guard !cursors.contains(where: { $0.label == label }) else {
                throw CompletionError("Cursor \(label) appears twice. Use a different number for each position.")
            }
            cursors.append((index, label))
        }
        return cursors
    }
}
