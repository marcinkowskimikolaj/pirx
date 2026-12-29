import Foundation
import Testing
@testable import PirxBar

@Suite struct UninstallTests {
    @Test("Everything in the guide is gone after the app has quit, and nothing next to it")
    func cleans() throws {
        let files = FileManager.default, home = files.temporaryDirectory.appendingPathComponent("pirx usuwanie \(UUID().uuidString)")
        defer { try? files.removeItem(at: home) }
        let domain = "pl.simplify.pirx.test-usuwania"
        var plan = Uninstall(home: home, domains: [domain], keychain: nil, permissions: nil)
        plan.home = home
        let neighbour = home.appendingPathComponent("Library/Application Support/Inny program")
        for folder in plan.folders + [neighbour] {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: folder.appendingPathComponent("plik"))
        }
        try run("/usr/bin/defaults", ["write", domain, "a", "1"])
        // Stands for the app that is still closing.
        let app = Process()
        (app.executableURL, app.arguments) = (URL(fileURLWithPath: "/bin/sleep"), ["1"])
        try app.run()
        let cleaner = plan.cleaner(after: app.processIdentifier)
        try cleaner.run()
        usleep(300_000)
        #expect(files.fileExists(atPath: plan.folders[0].path))
        cleaner.waitUntilExit()
        #expect(plan.folders.allSatisfy { !files.fileExists(atPath: $0.path) })
        #expect(files.fileExists(atPath: neighbour.appendingPathComponent("plik").path))
        #expect(throws: (any Error).self) { try run("/usr/bin/defaults", ["read", domain, "a"]) }
    }

    @Test("The guide names each place that is removed")
    func guide() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for name in ["docs/przewodniki/odinstalowanie.md", "docs/en/uninstall.md"] {
            let text = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8), plan = Uninstall(home: URL(fileURLWithPath: "/~"))
            for folder in plan.folders { #expect(text.contains("~" + folder.path.dropFirst(2)), "\(name): \(folder.path)") }
            for domain in plan.domains + [plan.keychain ?? ""] { #expect(text.contains(domain)) }
        }
    }

    private func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        (process.executableURL, process.arguments) = (URL(fileURLWithPath: tool), arguments)
        (process.standardOutput, process.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice)
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 { throw CocoaError(.fileNoSuchFile) }
    }
}
