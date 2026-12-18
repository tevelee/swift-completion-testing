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
        var flags = ["-sdk", sdk]
        #elseif os(Linux)
        let compiler = try run("/usr/bin/env", ["which", "swiftc"])
        let library = "lib/libsourcekitdInProc.so"
        var flags: [String] = []
        #else
        #error("CompletionTesting requires a macOS or Linux host toolchain.")
        #endif

        let root = URL(fileURLWithPath: compiler).deletingLastPathComponent().deletingLastPathComponent()
        if let message = ct_sourcekit_load(root.appendingPathComponent(library).path) {
            defer { free(message) }
            throw CompletionError("Unable to load SourceKit: \(String(cString: message))")
        }

        // SwiftPM puts compiled modules next to the test binary or its .xctest bundle.
        if let modules = moduleDirectory() {
            flags += ["-I", modules.path]
        }
        arguments = flags
    }
}

private func moduleDirectory() -> URL? {
    let arguments = CommandLine.arguments
    let bundle = arguments.firstIndex(of: "--test-bundle-path").flatMap { index in
        arguments.dropFirst(index + 1).first
    }
    let executable = URL(fileURLWithPath: bundle ?? arguments[0]).resolvingSymlinksInPath()
    var directory = executable.deletingLastPathComponent()
    while directory.path != "/" {
        let modules = directory.appendingPathComponent("Modules")
        if FileManager.default.fileExists(atPath: modules.appendingPathComponent("CompletionTesting.swiftmodule").path) {
            return modules
        }
        directory.deleteLastPathComponent()
    }
    return nil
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

func query(_ source: String, flags: [String]) throws -> [Completion] {
    let parts = source.components(separatedBy: "#^HERE^#")
    guard parts.count == 2 else {
        throw CompletionError("Place exactly one #^HERE^# marker at the completion point.")
    }
    let toolchain = try Toolchain.current.get()
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try files.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: directory) }
    let file = directory.appendingPathComponent("Client.swift")
    try parts.joined().write(to: file, atomically: true, encoding: .utf8)

    let arguments = [file.path] + toolchain.arguments + flags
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
