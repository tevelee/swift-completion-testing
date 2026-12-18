import CompletionTesting
import Foundation
import Testing

@Test func dynamicLibraryInCustomDirectory() throws {
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent("Library test \(UUID().uuidString)")
    try files.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: directory) }

    let file = directory.appendingPathComponent("Transport.swift")
    try "public enum Vehicle { case train, bicycle }".write(to: file, atomically: true, encoding: .utf8)
    let compiler = Process()
    compiler.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    compiler.arguments = ["swiftc", "-emit-library", "-emit-module", "-module-name", "Transport", file.path]
    compiler.currentDirectoryURL = directory
    try compiler.run()
    compiler.waitUntilExit()
    try #require(compiler.terminationStatus == 0)

    assertCompletions(imports: ["Transport"], flags: [.importPath(directory)], matching: \.isEnumCase, record: .never) {
        "let choice: Vehicle = .#^HERE^#"
    } matches: {
        """
        bicycle
        train
        """
    }
}
