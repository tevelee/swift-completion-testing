import CompletionTesting
import Testing

@Suite(.completion(record: .never))
struct ModuleTests {
    @Test func generatedModuleMap() throws {
        let items = try completions(in: "func read(_ value: CTWeather) { _ = value.#^HERE^# }", imports: ["CWeather"])
        #expect(Set(items.map(\.name)).isSuperset(of: ["humidity", "temperature"]))
    }

    @Test func customModuleMap() throws {
        let items = try completions(in: "func read(_ value: CTAltitude) { _ = value.#^HERE^# }", imports: ["CAltitude"])
        #expect(Set(items.map(\.name)).isSuperset(of: ["feet", "meters"]))
    }

    @Test func systemLibrary() throws {
        let items = try completions(in: "func read(_ value: CTPoint) { _ = value.#^HERE^# }", imports: ["SystemPoint"])
        #expect(Set(items.map(\.name)).isSuperset(of: ["latitude", "longitude"]))
    }

    @Test func pluginExecutable() throws {
        let items = try completions(
            in: """
                @AddValue struct Container {}
                let result = Container().#^HERE^#
                """,
            imports: ["FixtureMacros"]
        )
        #expect(items.contains { $0.name == "generatedValue" })
    }
}
