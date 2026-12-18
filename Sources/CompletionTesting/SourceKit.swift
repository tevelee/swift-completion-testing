import CSourceKit
import Foundation

struct CompletionError: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}

private struct Toolchain: Sendable {
    // Swift initializes a static property once, including under parallel Swift Testing.
    static let current = Result { try Toolchain() }
    let arguments: [String]

    private init() throws {
        #if os(macOS)
            let compiler = try run("/usr/bin/xcrun", ["--find", "swiftc"])
            let sdk = try run("/usr/bin/xcrun", ["--sdk", "macosx", "--show-sdk-path"])
            let library = "lib/sourcekitd.framework/sourcekitd"
            let flags = ["-sdk", sdk]
        #elseif os(Linux)
            let paths = ProcessInfo.processInfo.environment["PATH", default: ""].split(separator: ":")
            guard
                let compiler = paths.lazy.map({ String($0) + "/swiftc" }).first(where: {
                    FileManager.default.isExecutableFile(atPath: $0)
                })
            else { throw CompletionError("Cannot locate swiftc on PATH.") }
            let library = "lib/libsourcekitdInProc.so"
            let flags: [String] = []
        #else
            #error("CompletionTesting requires a macOS or Linux host toolchain.")
        #endif

        let root = URL(fileURLWithPath: compiler).resolvingSymlinksInPath()
            .deletingLastPathComponent().deletingLastPathComponent()
        if let message = ct_sourcekit_load(root.appendingPathComponent(library).path) {
            defer { free(message) }
            throw CompletionError("Unable to load SourceKit: \(String(cString: message))")
        }

        arguments = flags + (try moduleSearchFlags.get()).flatMap(\.arguments)
    }
}

private func run(_ path: String, _ arguments: [String]) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    let output = Pipe()
    process.standardOutput = output
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let value = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    guard process.terminationStatus == 0, !value.isEmpty else {
        throw CompletionError("Cannot locate Swift toolchain using \(path) \(arguments.joined(separator: " ")).")
    }
    return value
}

private struct Response: Decodable {
    let results: [Completion]
    private enum CodingKeys: String, CodingKey {
        case results = "key.results"
    }
}

private func quoted(_ value: some Encodable) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    return try String(decoding: encoder.encode(value), as: UTF8.self)
}

func query(
    _ input: CompletionInput, mode: CompletionMode, flags: [CompletionFlag], requireResults: Bool = false
) throws -> [Completion] {
    let toolchain = try Toolchain.current.get()
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try files.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: directory) }
    let file = directory.appendingPathComponent(mode == .main ? "main.swift" : "Client.swift")
    try input.source.write(to: file, atomically: true, encoding: .utf8)

    let arguments = [file.path] + toolchain.arguments + mode.arguments + flags.flatMap(\.arguments)
    let path = try quoted(file.path)
    let context = """
        key.sourcefile: \(path)
        key.offset: \(input.offset)
        key.compilerargs: \(try quoted(arguments))
        """
    func unfiltered() throws -> [Completion] {
        let response: Response = try send("key.request: source.request.codecomplete\n" + context)
        if requireResults && response.results.isEmpty {
            throw CompletionError(
                "SourceKit returned no suggestions at \(input.marker). Check imports, compiler flags and cursor placement."
            )
        }
        return response.results
    }

    let matches: [Completion]
    if input.prefix.isEmpty {
        matches = try unfiltered()
    } else if input.matching == .fuzzy {
        matches = try fuzzyMatches(input.prefix, context: context, path: path)
        // An assertion can record no matches only at a valid completion point.
        if requireResults && matches.isEmpty { _ = try unfiltered() }
    } else {
        matches = try unfiltered().filter { $0.name.hasPrefix(input.prefix) }
    }
    return resolvingDeclarationTypes(matches)
}

private func fuzzyMatches(_ text: String, context: String, path: String) throws -> [Completion] {
    // SourceKit only applies filtertext to a completion session. Each request owns
    // a unique temporary path, so concurrent tests never share a session.
    let session = "key.name: \(path)\n" + context
    let open = """
        key.request: source.request.codecomplete.open
        \(session)
        key.codecomplete.options: { key.codecomplete.filtertext: \(try quoted(text)) }
        """
    struct Closed: Decodable {}
    defer {
        let _: Closed? = try? send("key.request: source.request.codecomplete.close\n" + session)
    }
    let response: Response = try send(open)
    return response.results
}

private func send<Value: Decodable>(_ yaml: String) throws -> Value {
    var error: UnsafeMutablePointer<CChar>?
    guard let json = ct_sourcekit_request(yaml, &error) else {
        defer { free(error) }
        throw CompletionError(error.map { String(cString: $0) } ?? "SourceKit did not return a response.")
    }
    defer { free(json) }
    let data = Data(bytes: json, count: strlen(json))
    return try JSONDecoder().decode(Value.self, from: data)
}

private struct DemangledNames: Decodable {
    let results: [Symbol]
    enum CodingKeys: String, CodingKey { case results = "key.results" }

    struct Symbol: Decodable {
        let name: String?
        enum CodingKeys: String, CodingKey { case name = "key.name" }
    }
}

private func resolvingDeclarationTypes(_ results: [Completion]) -> [Completion] {
    var indices: [Int] = []
    var symbols: [String] = []
    for (index, item) in results.enumerated() {
        // SourceKit lists the declaration first, followed by any requirements it implements.
        guard let usr = item.associatedUSRs?.split(separator: " ").first, usr.hasPrefix("s:") else { continue }
        indices.append(index)
        symbols.append("$s" + usr.dropFirst(2))
    }

    // One batch per cursor. Older toolchains may omit USRs or lack demangling support.
    guard !symbols.isEmpty, let names = try? quoted(symbols) else { return results }
    let request = """
        key.request: source.request.demangle
        key.simplified: 1
        key.names: \(names)
        """
    guard let response: DemangledNames = try? send(request), response.results.count == indices.count else {
        return results
    }
    var items = results
    for (index, symbol) in zip(indices, response.results) {
        guard let name = symbol.name else { continue }
        items[index].declaringType = declarationOwner(of: name, member: results[index].baseName)
    }
    return items
}

/// Simplified Swift symbols look like "static Outer.Search.find<A>(using:)".
private func declarationOwner(of symbol: String, member: String) -> String? {
    let declaration = symbol.hasPrefix("static ") ? symbol.dropFirst("static ".count) : symbol[...]
    let path = declaration.prefix { $0 != "(" }
    let components = path.split(separator: ".").map { $0.prefix { $0 != "<" } }
    guard components.count > 1, components.last == Substring(member),
        components.allSatisfy({ !$0.isEmpty && !$0.contains(where: \.isWhitespace) })
    else { return nil }
    return components.dropLast().joined(separator: ".")
}
