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

func query(_ source: String, mode: CompletionMode, flags: [CompletionFlag]) throws -> [Completion] {
    let parts = source.components(separatedBy: "#^HERE^#")
    guard parts.count == 2 else {
        throw CompletionError("Place exactly one #^HERE^# marker at the completion point.")
    }
    let toolchain = try Toolchain.current.get()
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try files.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: directory) }
    let file = directory.appendingPathComponent(mode == .main ? "main.swift" : "Client.swift")
    try parts.joined().write(to: file, atomically: true, encoding: .utf8)

    let arguments = [file.path] + toolchain.arguments + mode.arguments + flags.flatMap(\.arguments)
    let yaml = """
        key.request: source.request.codecomplete
        key.sourcefile: \(try quoted(file.path))
        key.offset: \(parts[0].utf8.count)
        key.compilerargs: \(try quoted(arguments))
        """
    var error: UnsafeMutablePointer<CChar>?
    guard let json = ct_sourcekit_request(yaml, &error) else {
        defer { free(error) }
        throw CompletionError(error.map { String(cString: $0) } ?? "SourceKit did not return a response.")
    }
    defer { free(json) }
    let data = Data(bytes: json, count: strlen(json))
    return try JSONDecoder().decode(Response.self, from: data).results
}
