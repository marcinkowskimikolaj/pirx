import AppKit
import ApplicationServices
import PirxCore
import UniformTypeIdentifiers

// ---------------------------------------------------------------------------
// FilePanel — answer the window in which an app asks for a file
//
// macOS draws these windows in a process of their own. An app shows them and
// lets others read them, but keys and clicks for the app never get there. So
// they go to that process: "/" opens its line for a path, which takes the whole
// path as its value, and the button is pressed like any other. All of it works
// behind the front app. That it can be done this way was found by
// OpenComputerUse (MIT); a click with ⌘ held is what keeps the app behind.
// ---------------------------------------------------------------------------

/// Everything here waits for another process: never on the main thread.
struct FilePanel: @unchecked Sendable {
    private let app: AXUIElement, panel: AXUIElement
    /// It asks where to save, and not what to open.
    var saves: Bool { nameField() != nil }
    private let service: pid_t, window: Behind.Window

    /// The one that `pid` shows now. `work`: only in or over these windows, because another one is the person's.
    init?(of pid: pid_t, in work: [AXRef]) {
        app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1.5)
        let windows = Self.elements(app, "AXWindows") + [Self.element(app, "AXFocusedWindow")].compactMap { $0 }
        func isOurs(_ window: AXUIElement) -> Bool {
            work.isEmpty || [window, AXActions.window(under: AXRef(window))?.element].compactMap { $0 }.contains { one in work.contains { CFEqual($0.element, one) } }
        }
        let shown = windows.filter(isOurs).flatMap { [$0] + Self.elements($0, "AXChildren").filter { TargetReader.text($0, "AXRole") == "AXSheet" } }
        let services = Self.services()
        for one in shown { if let found = services.first(where: { $0.window.frame == Self.frame(one) }) {
            (panel, service, window) = (one, found.pid, found.window)
            return
        } }
        return nil
    }

    /// Go to `file` and press the button. nil: done; otherwise what went wrong. `mayGo` is asked before each part of it.
    func choose(_ file: URL, while mayGo: () -> Bool) -> String? {
        let stopped = "Stopped before the file was chosen."
        guard waitFor(3, { buttons().contains { !TargetReader.text($0, "AXTitle").isEmpty } }) else { return "The window for files is not ready yet. Try again." }
        let name = nameField(), folder = file.deletingLastPathComponent()
        // Under a busy app the window now and then misses a key, or shows the file as chosen and leaves its button grey.
        // A person would do it once more, and that helps.
        var problem: String?
        for _ in 0..<3 {
            guard mayGo() else { return stopped }
            wake()
            problem = fill(name, with: file, in: folder)
            if problem == nil { break }
        }
        if let problem { return problem }
        guard let button = mainButton() else { return "The window for files has no button to go on." }
        guard mayGo() else { return stopped }
        // It answers with an error although it works.
        AXUIElementPerformAction(button, kAXPressAction as CFString)
        guard waitFor(4, { !Self.services().contains { $0.window.id == window.id } }) else { return "The window for files is still open. `look` at it: it may ask whether to replace a file." }
        return nil
    }

    /// Up to the button, which is awake then. nil: done.
    /// The name of the one file that is marked in the list now.
    func selectedFile() -> String? {
        var pending = [(panel, false)], names: [String] = [], reads = 0
        while let (element, isIn) = pending.popLast(), reads < 1500 {
            reads += 1
            let role = TargetReader.text(element, "AXRole"), isMarked = isIn || (Self.value(element, "AXSelected") as? Bool) == true
            if isMarked, role == "AXTextField" || role == "AXStaticText" || role == "AXImage" {
                let name = Self.value(element, "AXFilename") as? String ?? (role == "AXImage" ? "" : TargetReader.text(element, "AXValue"))
                if !name.isEmpty { names.append(name) }
                if role != "AXImage" { continue }
            }
            // The sidebar has a marked row too.
            if role == "AXOutline", TargetReader.text(element, "AXIdentifier").lowercased().contains("sidebar") { continue }
            pending += Self.elements(element, "AXChildren").reversed().map { ($0, isMarked) }
        }
        return names.first { ($0 as NSString).pathExtension.count > 1 } ?? names.first
    }

    private func fill(_ name: AXUIElement?, with file: URL, in folder: URL) -> String? {
        if let name {
            // On a name "/" is a letter of it, so the list of files gets the keys first.
            if let list = parts().first(where: { ["AXBrowser", "AXScrollArea", "AXOutline", "AXList", "AXSplitGroup"].contains(TargetReader.text($0, "AXRole")) && TargetReader.text($0, "AXDescription") != "sidebar" }) {
                AXUIElementSetAttributeValue(list, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            }
            guard go(to: folder.path) else { return "The window for files did not take the folder." }
            AXUIElementSetAttributeValue(name, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(name, kAXValueAttribute as CFString, file.lastPathComponent as CFString)
            guard waitFor(1, { file.lastPathComponent.hasPrefix(TargetReader.text(name, "AXValue")) && !TargetReader.text(name, "AXValue").isEmpty }) else { return "The window for files did not take the name." }
        } else if !go(to: file.path) { return "The window for files did not take the path." }
        // The list of the folder comes a moment later, and only then the button wakes up.
        usleep(400_000)
        guard waitFor(2, { mainButton().map { Self.value($0, "AXEnabled") as? Bool == true } ?? false }) else { return "The app does not take this file: its button stays grey. It may want another kind." }
        return nil
    }

    // MARK: Its parts

    private func parts() -> [AXUIElement] {
        func inside(_ element: AXUIElement, _ depth: Int) -> [AXUIElement] {
            Self.elements(element, "AXChildren").flatMap { [$0] + (depth > 0 && ["AXGroup", "AXSplitGroup"].contains(TargetReader.text($0, "AXRole")) ? inside($0, depth - 1) : []) }
        }
        return inside(panel, 4)
    }
    private func buttons() -> [AXUIElement] { parts().filter { TargetReader.text($0, "AXRole") == "AXButton" } }

    /// "Open" or "Save": the default one, or the last one in the lowest row, in every language.
    private func mainButton() -> AXUIElement? {
        Self.element(panel, "AXDefaultButton") ?? buttons().filter { !TargetReader.text($0, "AXTitle").isEmpty }.map { ($0, Self.frame($0)) }
            .max { ($0.1.midY.rounded(), $0.1.maxX) < ($1.1.midY.rounded(), $1.1.maxX) }?.0
    }

    /// Where the name goes when it is about saving.
    private func nameField() -> AXUIElement? {
        parts().first { TargetReader.text($0, "AXRole") == "AXTextField" && TargetReader.text($0, "AXIdentifier") == "saveAsNameTextField" }
    }

    // MARK: Keys and clicks for its process

    /// It takes keys only after a click: here into the empty part of its lowest row. With ⌘ held no app comes forward.
    private func wake() {
        Behind.setKeyboard(true, window: window.id, of: service)
        usleep(80_000)
        let frames = buttons().map(Self.frame).filter { $0.width > 1 }
        guard let row = frames.map(\.midY).max() else { return }
        let left = parts().first { TargetReader.text($0, "AXRole") == "AXSplitter" }.map { Self.frame($0).maxX } ?? window.frame.minX
        let taken = ([CGRect(x: left, y: row, width: 0, height: 0)] + frames.filter { abs($0.midY - row) < 6 }).sorted { $0.minX < $1.minX }
        guard let gap = zip(taken, taken.dropFirst()).max(by: { $0.1.minX - $0.0.maxX < $1.1.minX - $1.0.maxX }), gap.1.minX - gap.0.maxX > 20 else { return }
        let point = CGPoint(x: (gap.0.maxX + gap.1.minX) / 2, y: row)
        for kind in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
            guard let event = CGEvent(mouseEventSource: nil, mouseType: kind, mouseCursorPosition: point, mouseButton: .left) else { continue }
            event.setIntegerValueField(.mouseEventClickState, value: 1)
            event.flags = .maskCommand
            Behind.address(event, to: window, at: point)
            post(event)
        }
        usleep(400_000)
    }

    /// Its line for a path: open, filled in and gone again.
    private func go(to path: String) -> Bool {
        // A field of the person with "/" in it is not this line.
        let before = Self.element(app, "AXFocusedUIElement")
        func line() -> AXUIElement? {
            Self.element(app, "AXFocusedUIElement").flatMap { now in
                before.map { CFEqual($0, now) } != true && TargetReader.text(now, "AXRole") == "AXTextField" && ["/", "~"].contains(TargetReader.text(now, "AXValue").prefix(1)) ? now : nil
            }
        }
        var field: AXUIElement?
        for _ in 0..<3 where field == nil {
            press(44, "/")
            _ = waitFor(1) { field = line(); return field != nil }
        }
        guard let field, AXUIElementSetAttributeValue(field, kAXValueAttribute as CFString, path as CFString) == .success else { return false }
        usleep(200_000)
        press(36, "\r")
        if waitFor(3, { line() == nil }) { return true }
        press(53, "\u{1B}")
        return false
    }

    private func press(_ code: CGKeyCode, _ sign: String) {
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: isDown)
            event?.flags = []
            event?.keyboardSetUnicodeString(stringLength: 1, unicodeString: Array(sign.utf16))
            event.map(post)
        }
    }

    private func post(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: PIRX_EVENT_TAG)
        event.postToPid(service)
        usleep(20_000)
    }

    // MARK: Reading

    private func waitFor(_ seconds: Double, _ isTrue: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        repeat {
            if isTrue() { return true }
            usleep(60_000)
        } while Date() < end
        return false
    }

    private static func services() -> [(pid: pid_t, window: Behind.Window)] {
        (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { row in
            guard row[kCGWindowLayer as String] as? Int == 0, let pid = row[kCGWindowOwnerPID as String] as? pid_t, let id = row[kCGWindowNumber as String] as? Int,
                let bounds = row[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary), frame.width > 100, frame.height > 100
            else { return nil }
            var path = [CChar](repeating: 0, count: 4096)
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0, String(cString: path).contains("openAndSavePanelService") else { return nil }
            return (pid, Behind.Window(id: id, frame: frame))
        }
    }

    private static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
    private static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        value(element, name).flatMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? unsafeDowncast($0, to: AXUIElement.self) : nil }
    }
    private static func elements(_ element: AXUIElement, _ name: String) -> [AXUIElement] { value(element, name) as? [AXUIElement] ?? [] }
    private static func frame(_ element: AXUIElement) -> CGRect {
        var point = CGPoint.zero, size = CGSize.zero
        if let place = value(element, "AXPosition"), CFGetTypeID(place) == AXValueGetTypeID() { AXValueGetValue(unsafeDowncast(place, to: AXValue.self), .cgPoint, &point) }
        if let space = value(element, "AXSize"), CFGetTypeID(space) == AXValueGetTypeID() { AXValueGetValue(unsafeDowncast(space, to: AXValue.self), .cgSize, &size) }
        return CGRect(origin: point, size: size)
    }
}

extension RealSession {
    /// Whether the step has opened a window that asks for a file.
    func asksForFile(pid: Int32) async -> Bool {
        guard liveScreenIsReal else { return false }
        let work = workWindow.flatMap { $0.pid == pid ? [$0.ref, $0.under].compactMap { $0 } : nil } ?? []
        return await Task.detached { FilePanel(of: pid, in: work) != nil }.value
    }

    /// Choose a file in the window an app shows for that, or say where to save.
    func chooseFile(_ call: AgentCall, turn: ClaudeTurn) async -> AgentReply {
        guard let place = agentMemories.memory(of: call.session).place else { return AgentReply("`look` at the app that asks for the file first.", isError: true) }
        let file = URL(fileURLWithPath: ((call.file ?? "") as NSString).expandingTildeInPath).standardizedFileURL.resolvingSymlinksInPath()
        // Keys, settings and what programs keep for themselves go nowhere, whatever a page says.
        guard FileSearch.isOfThePerson(file.path) else { return AgentReply("Only files in the person's own folders can be chosen, and no hidden ones.", isError: true) }
        let bundleId = bundleIdentifier(pid: place.pid) ?? ""
        guard liveSettings.blockedApps[bundleId] == nil, !isOffLimitsForAgents(name: place.app, bundleId: bundleId) else { return AgentReply("\(place.app) is off limits.", isError: true) }
        if isSystemSettings(name: place.app, bundleId: bundleId), settingsPane(pid: place.pid) != .free { return AgentReply("What is added in this pane is the person's to choose: `hand_over`.", isError: true) }
        let isThere = FileManager.default.fileExists(atPath: file.path), pid = pid_t(place.pid)
        // It comes up a moment after the button for it.
        var panel: FilePanel?
        for _ in 0..<25 where panel == nil {
            if case .tab? = followWindow(pid: place.pid) { break }
            let work = workWindow.flatMap { $0.pid == place.pid ? [$0.ref, $0.under].compactMap { $0 } : nil } ?? []
            guard behindApp == nil || !work.isEmpty else { break }
            panel = await Task.detached { FilePanel(of: pid, in: work) }.value
            if panel == nil { try? await Task.sleep(for: .milliseconds(200)) }
        }
        guard let panel else { return AgentReply("\(place.app) shows no window for files. Click the button that opens it first.", isError: true) }
        let saves = panel.saves
        guard isThere || saves else { return AgentReply("There is no such file. `files` finds one by its name.", isError: true) }
        guard !(isThere && saves) else { return AgentReply("There already is a \u{201C}\(file.lastPathComponent)\u{201D} there. Choose another name, or ask the person whether to save over it.", isError: true) }
        // A folder would take along whatever is hidden in it.
        let about = try? file.resourceValues(forKeys: [.contentTypeKey, .isAliasFileKey])
        guard saves || about?.contentType?.conforms(to: .directory) != true && about?.isAliasFile != true else { return AgentReply("Only a file can be chosen: no folder, no app and no alias.", isError: true) }
        let additions = turn.additions
        while turn.isHeld, !turn.ended { try? await Task.sleep(for: .milliseconds(30)) }
        guard !turn.ended else { return ClaudeTurn.over }
        guard turn.additions == additions, !brainHasUnread else { return ClaudeTurn.addedMeanwhile }
        if guest?.worksAlone != true, liveSettings.policy != .always {
            let input = (try? JSONSerialization.data(withJSONObject: ["plik": file.path, "aplikacja": place.app])).map { String(decoding: $0, as: UTF8.self) } ?? ""
            guard let askConsent, await askConsent(ToolUse(name: "mcp__pliki__wybierz", input: input)) != .showOnly, !turn.ended else {
                return AgentReply("The person said no. Do not try it another way.", isError: true)
            }
            guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
        }
        let title = saves ? L("Zapisuję jako „\(file.lastPathComponent)”") : L("Wybieram „\(file.lastPathComponent)”")
        send(.stepsUpdated(turn.steps + [Step(title: title, status: .current, detail: "brain")]))
        let problem = await Task.detached {
            panel.choose(file) {
                while turn.isHeld, !turn.ended { usleep(30_000) }
                return !turn.ended && turn.additions == additions
            }
        }.value
        actionLog.record(ActionLogEntry(request: withLoggedText(), action: "File", target: file.lastPathComponent, app: place.app, result: problem == nil ? "done" : "failed"))
        turn.steps.append(Step(title: title, status: .completed))
        if turn.ended { return ClaudeTurn.over }
        if let problem { return turn.additions == additions ? AgentReply(problem, isError: true) : ClaudeTurn.addedMeanwhile }
        turn.forgetTries()
        // Its own window is gone, and what the app opens now comes from this step. Not while the person is in that app.
        if !isInFront(place.pid), let work = workWindow, work.under == nil, !AXActions.exists(work.ref) { workWindow = nil }
        return AgentReply("Done: \u{201C}\(file.lastPathComponent)\u{201D} \(saves ? "is saved there" : "is chosen").")
    }
}
