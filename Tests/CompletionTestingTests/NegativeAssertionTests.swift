import CompletionTesting
import Testing

@Suite(.completion(imports: ["Fixture"]))
struct NegativeAssertionTests {
    @Test func unrelatedSuggestionsAreAllowed() {
        assertNoCompletions(matching: .named("shortest")) {
            "tree(using: .1️⃣)"
        }
        func isPrim(_ item: Completion) -> Bool { item.baseName == "prim" }
        assertNoCompletions(matching: isPrim) {
            "route(using: .1️⃣)"
        }
    }

    @Test func rejectsUnexpectedOverloadAtSecondCursor() {
        withKnownIssue("The second cursor offers the forbidden overload") {
            assertNoCompletions(matching: .named("shortest(limit:)")) {
                """
                tree(using: .1️⃣)
                route(using: .2️⃣)
                """
            }
        } matching: { issue in
            let text = String(describing: issue)
            return text.contains("2️⃣") && text.contains("shortest(limit: Int) → Route")
        }
    }

    @Test func invalidCursorIsNotEvidenceOfAbsence() {
        withKnownIssue("A missing cursor must fail the assertion") {
            assertNoCompletions(matching: .methods) {
                "tree(using: .prim())"
            }
        } matching: { issue in
            String(describing: issue).contains("Expected a completion placeholder")
        }
    }
}
