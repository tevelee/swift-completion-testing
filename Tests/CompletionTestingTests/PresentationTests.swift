import CompletionTesting
import Testing

@Suite(.completion(record: .never))
struct PresentationTests {
    private let source = """
        struct Message {
            /// Sends the message.
            ///
            /// - Parameter user: Their name.
            func send(to user: String, copies: Int = 1) {}
            /// The message subject.
            var title: String { "" }
            func edit(_ body: (String) -> Void) {}
        }
        Message().1️⃣
        """

    @Test func insertionTemplates() {
        assertCompletions(.insertions, matching: .methods) {
            source
        } matches: {
            """
            edit(<#body: (String) -> Void#>)
            send(to: <#String#>)
            send(to: <#String#>, copies: <#Int#>)
            """
        }
    }

    @Test func documentation() {
        assertCompletions(.documentation, matching: .declaredBy("Message")) {
            source
        } matches: {
            """
            edit(:) // (no summary)
            send(to:) // Sends the message.
            send(to:copies:) // Sends the message.
            title // The message subject.
            """
        }
    }

    @Test func sourceKitMetadata() throws {
        let items = try completions(in: source)
        let send = try #require(items.first { $0.name == "send(to:)" })
        #expect(send.insertion == "send(to: <#T##String#>)")
        #expect(send.documentation == "Sends the message.")
    }

    @Test func argumentLabel() {
        assertCompletions(.insertions) {
            "func invite(email: String) {}; invite(em1️⃣)"
        } matches: {
            "email: <#String#>"
        }
    }
}
