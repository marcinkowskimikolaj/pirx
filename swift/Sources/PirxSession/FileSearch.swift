import Foundation
import PirxCore
import os
import UniformTypeIdentifiers

/// Files by name. Finder would look at every one and answer nobody meanwhile.
/// Spotlight knows them at once, but its index can lack most of them, so the
/// person's folders are looked through as well: 80,000 files take a second.
enum FileSearch {
    static let limit = 25

    static func reply(for name: String) async -> AgentReply {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2, name.count <= 200 else { return AgentReply("Give at least two letters of the `name`.", isError: true) }
        async let indexed = run(name), seen = walk(for: name, seconds: 2.5)
        let paths = await Array(Set(indexed + seen.found)), left = await seen.left
        let found = newest(paths.filter(isOfThePerson))
        // Said out loud: a file that is there and not found is worse than a question of macOS.
        let missing = left.isEmpty ? "" : "\n[Not looked through, or not to the end: \(left.joined(separator: ", ")). macOS may be asking the person whether Pirx may look there: tell them.]"
        guard !found.isEmpty else { return AgentReply("No file or folder of the person has \u{201C}\(name)\u{201D} in its name." + missing) }
        let more = paths.count > found.count ? "\n[Only the newest \(found.count) are listed.]" : ""
        return AgentReply("Newest first:\n" + found.map { "\($0.date.formatted(.iso8601.year().month().day()))  \($0.path)" }.joined(separator: "\n") + more + missing)
    }

    /// Every word of `name` is in it, whatever the case and the Polish letters; ".pdf" is an ending.
    static func matches(_ file: String, _ name: String) -> Bool {
        let file = foldPolish(file.precomposedStringWithCanonicalMapping), name = foldPolish(name)
        if name.hasPrefix("."), !name.contains(" ") { return file.hasSuffix(name) }
        let words = name.split { !$0.isLetter && !$0.isNumber }
        return !words.isEmpty && words.allSatisfy { file.contains($0) }
    }

    private static func walk(for name: String, seconds: Double) async -> (found: [String], left: [String]) {
        // A folder that does not answer, such as a cloud without a network, must not hold the rest.
        let result = OSAllocatedUnfairLock(initialState: (found: [String](), left: [String](), isDone: false))
        return await withCheckedContinuation { done in
            let finish: @Sendable () -> Void = {
                if let all = result.withLock({ $0.isDone ? nil : ($0.isDone = true, ($0.found, $0.left)).1 }) { done.resume(returning: (found: all.0, left: all.1)) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds + 1, execute: finish)
            DispatchQueue.global(qos: .userInitiated).async {
                let files = FileManager.default, home = files.homeDirectoryForCurrentUser, deadline = Date().addingTimeInterval(seconds)
                let own = (try? files.contentsOfDirectory(at: home, includingPropertiesForKeys: nil, options: .skipsHiddenFiles))?.filter { $0.lastPathComponent != "Library" } ?? []
                // Where most things are goes first.
                let usual = ["Documents", "Desktop", "Downloads"]
                let clouds = [home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs"), home.appendingPathComponent("Library/CloudStorage")]
                let folders = usual.map(home.appendingPathComponent) + clouds + own.filter { !usual.contains($0.lastPathComponent) }
                let atHome = own.map(\.path).filter { matches(($0 as NSString).lastPathComponent, name) }
                result.withLock { $0.found = atHome }
                let there = folders.filter { files.fileExists(atPath: $0.path) }
                result.withLock { $0.left = there.map(\.lastPathComponent) }
                for folder in there {
                    // Without the permission this fails; while macOS asks for it, it waits.
                    guard (try? files.contentsOfDirectory(atPath: folder.path)) != nil, let all = files.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
                    for case let file as URL in all {
                        if Date() > deadline { return finish() }
                        if ["node_modules", "DerivedData", "build"].contains(file.lastPathComponent) || isLibrary(file, home: home) { all.skipDescendants(); continue }
                        if matches(file.lastPathComponent, name), result.withLock({ $0.found.append(file.path); return $0.found.count > 500 }) { return finish() }
                    }
                    result.withLock { $0.left.removeAll { $0 == folder.lastPathComponent } }
                }
                finish()
            }
        }
    }

    /// What Music and TV keep for themselves: macOS asks the person about it, and a search for a file is no reason to.
    static func isLibrary(_ folder: URL, home: URL) -> Bool {
        ["Music/Music", "Music/iTunes", "Movies/TV"].contains { home.appendingPathComponent($0).path.caseInsensitiveCompare(folder.path) == .orderedSame }
    }

    /// What programs keep for themselves is of no use here.
    static func isOfThePerson(_ path: String) -> Bool {
        // Most disks do not tell capital letters from small ones.
        let path = path.lowercased(), home = NSHomeDirectory().lowercased()
        guard path.hasPrefix(home + "/") || path.hasPrefix("/volumes/") else { return false }
        let cloud = ["/library/cloudstorage/", "/library/mobile documents/com~apple~clouddocs/"].map { home + $0 }.first { path.hasPrefix($0) }
        let parts = path.dropFirst(cloud?.count ?? 0).split(separator: "/")
        return !parts.contains { $0.hasPrefix(".") || ["library", "node_modules", "deriveddata"].contains($0) } && !parts.dropLast().contains { $0.hasSuffix(".app") }
    }

    /// Something to read or edit. What can run is opened by the person alone.
    static func isDocument(_ file: URL) -> Bool {
        guard let type = (try? file.resourceValues(forKeys: [.contentTypeKey]))?.contentType else { return false }
        if type.conforms(to: .folder) { return true }
        let runs: [UTType] = [.executable, .script, .application, .html, .diskImage, .sourceCode]
        return (type.conforms(to: .content) || type.conforms(to: .text)) && !runs.contains { type.conforms(to: $0) }
    }

    private static func newest(_ paths: [String]) -> [(path: String, date: Date)] {
        paths.prefix(3000).map { path in
            (path, (try? URL(fileURLWithPath: path).resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast)
        }
        .sorted { $0.1 > $1.1 }.prefix(limit).map { (path: $0.0, date: $0.1) }
    }

    private static func run(_ name: String) async -> [String] {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process(), output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
                // As one argument after its flag, the name cannot be a flag or a query.
                process.arguments = ["-name", name]
                (process.standardOutput, process.standardError, process.standardInput) = (output, FileHandle.nullDevice, FileHandle.nullDevice)
                guard (try? process.run()) != nil else { return done.resume(returning: []) }
                DispatchQueue.global().asyncAfter(deadline: .now() + 5) { if process.isRunning { process.terminate() } }
                let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                process.waitUntilExit()
                done.resume(returning: text.split(whereSeparator: \.isNewline).map(String.init))
            }
        }
    }
}
