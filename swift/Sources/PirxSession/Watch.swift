import AppKit
import PirxCore
import os

// ---------------------------------------------------------------------------
// Watch — "daj znać, gdy pobieranie się skończy"
//
// The model says once what to wait for and is done. Looking again costs no
// model and blocks nothing. What comes after is the person's own request once
// more: no words of the model or of a page wait here to be carried out.
// ---------------------------------------------------------------------------

public struct WatchResult: Sendable, Equatable {
    public var request: String
    public var text: String
    public var happened: Bool
    /// The request says what to do then.
    public var goesOn: Bool
}

enum WatchFor: Sendable, Equatable {
    case says(String), gone(String)
    case download(DownloadState)
}

/// Whether something was downloaded since `began`, from the names in the folder alone.
struct DownloadState: Sendable, Equatable {
    var began: Date
    var sawPart = false

    static func isPart(_ name: String) -> Bool { ["crdownload", "download", "part", "partial", "opdownload"].contains((name as NSString).pathExtension.lowercased()) }

    mutating func isDone(_ files: [(name: String, added: Date)]) -> Bool {
        if files.contains(where: { Self.isPart($0.name) }) {
            sawPart = true
            return false
        }
        return sawPart || files.contains { $0.added > began }
    }
}

final class Watching: Sendable {
    static let limit = 5
    let tasks = OSAllocatedUnfairLock(initialState: [UUID: Task<Void, Never>]())
}

extension RealSession {
    /// Something to wait for that takes longer than a request should.
    func watch(_ call: AgentCall, turn: ClaudeTurn) async -> AgentReply {
        turn.stopRecording()
        guard watching.tasks.withLock({ $0.count }) < Watching.limit else { return AgentReply("Five things are watched already. The person ends them with “stop watching” („przestań pilnować”).", isError: true) }
        let minutes = min(max(call.amount ?? 120, 1), 480)
        let request = withLock { self.request }?.info.text ?? ""
        var wanted: WatchFor, app = "", pid: Int32 = 0, host: String?
        if call.kind == "download" {
            wanted = .download(DownloadState(began: Date()))
            // Asks macOS for the folder now, while the person is here.
            if case .download(var state) = wanted { _ = state.isDone(Self.downloads()); wanted = .download(state) }
        } else {
            guard let text = call.text?.trimmingCharacters(in: .whitespacesAndNewlines), text.count >= 2, let place = agentMemories.memory(of: call.session).place else {
                return AgentReply("Look at the window first, then give the `text` to wait for.", isError: true)
            }
            wanted = call.kind == "gone" ? .gone(text) : .says(text)
            (app, pid, host) = (place.app, place.pid, pageHost(pid: place.pid))
            if await isTrue(&wanted, app: app, pid: pid, host: host) == true { return AgentReply("That is so already. Nothing to watch.") }
        }
        let id = UUID(), first = wanted
        let (done, missed) = switch wanted {
        case .says(let text): (L("Już. W oknie \(app) jest „\(text)”."), L("w oknie \(app) nie pojawiło się „\(text)”"))
        case .gone(let text): (L("Już. Z okna \(app) zniknęło „\(text)”."), L("w oknie \(app) wciąż jest „\(text)”"))
        case .download: (L("Pobieranie skończone."), L("żadne pobieranie się nie skończyło"))
        }
        let goesOn = call.goesOn == true
        // Without it macOS slows an app without windows down to a stop.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Pirx watches for something")
        let task = Task.detached(priority: .utility) { [weak self] in
            defer { ProcessInfo.processInfo.endActivity(activity) }
            var wanted = first
            let began = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Date().timeIntervalSince(began) < 600 ? 4 : 15))
                guard !Task.isCancelled, let self else { return }
                let isOver = Date().timeIntervalSince(began) > Double(minutes) * 60
                // A request reads and works in windows itself.
                if !isOver, self.withLock({ self.request != nil }) { continue }
                let happened = await self.isTrue(&wanted, app: app, pid: pid, host: host) == true
                guard happened || isOver else { continue }
                guard self.watching.tasks.withLock({ $0.removeValue(forKey: id) }) != nil else { return }
                let text = happened ? done : L("Pilnowałem \(minutes) min: \(missed).")
                self.onWatch?(WatchResult(request: request, text: text, happened: happened, goesOn: goesOn && happened))
                return
            }
        }
        watching.tasks.withLock { $0[id] = task }
        return AgentReply("Watching for \(minutes) minutes. End now with one sentence that says what you watch for\(goesOn ? "; the rest of the request is done when it happens" : "").")
    }

    /// "Przestań pilnować". How many there were.
    @discardableResult
    public func stopWatching() -> Int {
        watching.tasks.withLock { tasks in
            defer { tasks = [:] }
            tasks.values.forEach { $0.cancel() }
            return tasks.count
        }
    }

    /// nil: it cannot be told now, as another page is shown there.
    private func isTrue(_ wanted: inout WatchFor, app: String, pid: Int32, host: String?) async -> Bool? {
        switch wanted {
        case .download(var state):
            let isDone = state.isDone(Self.downloads())
            wanted = .download(state)
            return isDone
        case .says(let text), .gone(let text):
            guard screenProbeOverride != nil || pageHost(pid: pid) == host, let screen = await readWindow(TargetInfo(appName: app, pid: pid)), !screen.isLoading else { return nil }
            let listing = agentListing(app: app, window: nil, reading: screen.reading, find: nil, isLoading: false, notes: [], menuCommands: [], frame: nil, id: { _ in "" })
            // An app that does not answer shows an empty window, in which everything is gone.
            guard !screen.reading.items.isEmpty else { return nil }
            let isThere = listing.range(of: text, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            if case .gone = wanted { return !isThere }
            return isThere
        }
    }

    private static func downloads() -> [(name: String, added: Date)] {
        let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.addedToDirectoryDateKey], options: .skipsHiddenFiles)) ?? []
        return files.map { ($0.lastPathComponent, (try? $0.resourceValues(forKeys: [.addedToDirectoryDateKey]))?.addedToDirectoryDate ?? .distantPast) }
    }
}
