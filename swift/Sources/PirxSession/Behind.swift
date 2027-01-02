import AppKit
import ApplicationServices
import PirxCore

// ---------------------------------------------------------------------------
// Behind — work in an app that is not in front
//
// The person goes on in one app, Pirx in another. Clicks and keys go to that
// app's process alone: the pointer, the front app and the person's keyboard
// stay theirs. The idea is Freefall's background mode (MIT); on top of it the
// app is told that its window has the keyboard, without which Safari hears
// keys and types nothing, and clicks carry their place in the window.
// ---------------------------------------------------------------------------

enum Behind {
    private typealias PostRecord = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt8>) -> Int32
    private typealias ProcessFor = @convention(c) (pid_t, UnsafeMutableRawPointer) -> Int32
    private typealias SetWindowPlace = @convention(c) (CGEvent, CGPoint) -> Void

    // shortcut: private functions of the window server, there is no public way. Without them
    // (a later macOS) native apps and Chromium still work, text fields of pages in Safari do not.
    private static let postRecord: PostRecord? = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
        .flatMap { dlsym($0, "SLPSPostEventRecordTo") }.map { unsafeBitCast($0, to: PostRecord.self) }
    private static let processFor: ProcessFor? = everywhere("GetProcessForPID").map { unsafeBitCast($0, to: ProcessFor.self) }
    private static let setWindowPlace: SetWindowPlace? = everywhere("CGEventSetWindowLocation").map { unsafeBitCast($0, to: SetWindowPlace.self) }
    private static func everywhere(_ name: String) -> UnsafeMutableRawPointer? { dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) }

    struct Window: Equatable { var id: Int, frame: CGRect }

    /// The app's window under `point`, an open menu before others; without one, the front window.
    static func window(of pid: pid_t, at point: CGPoint? = nil) -> Window? {
        find(of: pid, at: point, among: .optionOnScreenOnly) ?? find(of: pid, at: point, among: .optionAll)
    }

    /// `.optionAll`: also on a desktop that does not show, while the person has another app on the full screen.
    private static func find(of pid: pid_t, at point: CGPoint?, among options: CGWindowListOption) -> Window? {
        let all = CGWindowListCopyWindowInfo(options.union(.excludeDesktopElements), kCGNullWindowID) as? [[String: Any]] ?? []
        let own = all.compactMap { row -> Window? in
            guard row[kCGWindowOwnerPID as String] as? pid_t == pid, let id = row[kCGWindowNumber as String] as? Int,
                let layer = row[kCGWindowLayer as String] as? Int, point == nil ? layer == 0 : (0...200).contains(layer),
                let bounds = row[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                frame.width > 1, frame.height > 1
            else { return nil }
            return Window(id: id, frame: frame)
        }
        guard let kept = keptWindowNumbers(pid: pid) else { return point.flatMap { point in own.first { $0.frame.contains(point) } } ?? own.first }
        // Its own window or a menu over it, however many windows of the person lie on top.
        let mine = own.filter { !kept.theirs.contains($0.id) }
        return point.flatMap { point in mine.first { $0.frame.contains(point) } } ?? mine.first { $0.id == kept.mine } ?? mine.first
    }

    /// Whether windows in front of it hide all of the window.
    /// `now`: where it has just been moved to, which the list of windows learns a moment later.
    static func isCovered(_ number: Int, now: CGRect? = nil) -> Bool {
        let all = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { row -> Window? in
            guard row[kCGWindowLayer as String] as? Int == 0, row[kCGWindowAlpha as String] as? Double ?? 1 > 0.9, let id = row[kCGWindowNumber as String] as? Int,
                let bounds = row[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return nil }
            return Window(id: id, frame: frame)
        }
        guard let at = all.firstIndex(where: { $0.id == number }) else { return false }
        var screens = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        CGGetActiveDisplayList(16, &screens, &count)
        return isHidden(now ?? all[at].frame, under: all[..<at].map(\.frame), on: screens.prefix(Int(count)).map(CGDisplayBounds))
    }

    /// Looked at in a grid: a strip thinner than a step of it does not count.
    static func isHidden(_ frame: CGRect, under windows: [CGRect], on screens: [CGRect]) -> Bool {
        let step = 12.0
        for x in stride(from: frame.minX + 4, to: frame.maxX, by: step) {
            for y in stride(from: frame.minY + 4, to: frame.maxY, by: step) {
                let point = CGPoint(x: x, y: y)
                if screens.contains(where: { $0.contains(point) }), !windows.contains(where: { $0.contains(point) }) { return false }
            }
        }
        return true
    }

    /// The app whose window is on top at `point`.
    static func owner(at point: CGPoint) -> pid_t? {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return all.first { row in
            guard row[kCGWindowLayer as String] as? Int == 0, let bounds = row[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return false }
            return frame.contains(point)
        }?[kCGWindowOwnerPID as String] as? pid_t
    }

    /// Tell the app that `window` has the keyboard, or no longer. Nothing comes to the front.
    static func setKeyboard(_ isOn: Bool, window: Int, of pid: pid_t) {
        guard let postRecord, let processFor else { return }
        var process = [UInt32](repeating: 0, count: 2)
        guard processFor(pid, &process) == 0 else { return }
        func post(_ kind: UInt8, _ fill: (inout [UInt8]) -> Void) {
            var record = [UInt8](repeating: 0, count: 0xf8)
            (record[0x04], record[0x08]) = (0xf8, kind)
            withUnsafeBytes(of: UInt32(window).littleEndian) { record.replaceSubrange(0x3c..<0x40, with: $0) }
            fill(&record)
            _ = postRecord(&process, &record)
        }
        // "You are active", in the layout yabai found (MIT); Hush and OpenSkydive describe the pair after it.
        post(0x0d) { $0[0x8a] = isOn ? 1 : 2 }
        guard isOn else { return }
        // It drops the next one while it still takes in this one.
        usleep(60_000)
        for kind: UInt8 in [1, 2] {
            post(kind) { record in
                record[0x3a] = 0x10
                for index in 0x20..<0x30 { record[index] = 0xff }
            }
        }
    }

    /// Events for one process skip the hit test, so they have to name their window.
    static func address(_ event: CGEvent, to window: Window, at point: CGPoint) {
        for field in [51, 91, 92] { event.setIntegerValueField(CGEventField(rawValue: UInt32(field))!, value: Int64(window.id)) }
        setWindowPlace?(event, CGPoint(x: point.x - window.frame.minX, y: point.y - window.frame.minY))
    }

    /// Put the cursor of the field with the focus at its end, or select all of it.
    /// An app that is busy answers late, so it is asked again for `seconds`.
    /// `known`: the field that has just got the focus.
    static func moveCursor(selectingAll: Bool, in known: AXRef?, pid: pid_t, seconds: Double) -> Bool {
        let started = LiveClock.nowMs()
        repeat {
            // The field that was clicked goes first: around it can be another one, and all of that is the whole document.
            if let field = known.flatMap({ AXActions.isInFocus($0.element) ? $0.element : nil }) ?? AXActions.focusedField(pid: pid),
                moveCursor(selectingAll: selectingAll, in: field) { return true }
            usleep(50_000)
        } while LiveClock.nowMs() - started < seconds * 1000
        return false
    }

    private static func moveCursor(selectingAll: Bool, in field: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, kAXValueAttribute as CFString, &value) == .success, let text = value as? String else { return false }
        let length = (text as NSString).length
        if set(CFRange(location: selectingAll ? 0 : length, length: selectingAll ? length : 0), in: field) { return true }
        // Chrome counts the line breaks of an editor its own way: what is marked says whether that is all, and where the end is.
        let words = text.filter { !$0.isWhitespace }, breaks = max(1, text.count { $0.isNewline })
        // Only line breaks: no old text can get mixed up with the new one, and an editor of a page often marks none of them.
        guard !words.isEmpty else {
            _ = mark(CFRange(location: 0, length: length), in: field)
            return true
        }
        for extra in [0, breaks, -breaks] {
            guard let got = mark(CFRange(location: 0, length: length + extra), in: field) else { continue }
            var marked: CFTypeRef?
            guard AXUIElementCopyAttributeValue(field, kAXSelectedTextAttribute as CFString, &marked) == .success, (marked as? String)?.filter({ !$0.isWhitespace }) == words else { continue }
            return selectingAll || set(CFRange(location: got.location + got.length, length: 0), in: field)
        }
        return false
    }

    /// What the field says counts, not that it took the call.
    private static func set(_ range: CFRange, in field: AXUIElement) -> Bool {
        mark(range, in: field).map { $0.location == range.location && $0.length == range.length } == true
    }

    /// Mark `range`; what the field says is marked then.
    private static func mark(_ range: CFRange, in field: AXUIElement) -> CFRange? {
        var range = range, got: CFRange?
        guard let wanted = AXValueCreate(.cfRange, &range), AXUIElementSetAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, wanted) == .success else { return nil }
        for _ in 0..<5 {
            var now: CFTypeRef?, there = CFRange()
            if AXUIElementCopyAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, &now) == .success, let now,
                CFGetTypeID(now) == AXValueGetTypeID(), AXValueGetValue(now as! AXValue, .cfRange, &there) {
                got = there
                if there.location == range.location, there.length == range.length { return there }
            }
            usleep(20_000)
        }
        return got
    }
}

extension RealSession {
    /// The next request does not come from the person right now: it stays behind what they do.
    public func workBehindNext() { withLock { nextWorksBehind = true } }

    /// "W tle posprzątaj skrzynkę": the person wants to go on working meanwhile.
    static func asksForBehind(_ text: String) -> Bool {
        let said = foldedWords(text)
        guard zip(said, said.dropFirst()).contains(where: { $0 == "w" && $1 == "tle" }) || text.lowercased().contains("in the background") else { return false }
        // The background of a picture is another thing.
        return !said.contains { word in ["kolor", "obraz", "zdjec", "muzyk", "slajd", "grafik", "przezroczyst"].contains { word.hasPrefix($0) } }
    }

    /// A running app the request says by name: "W tle, w Safari: …".
    func appNamed(in text: String) -> ClaudeTurn.BehindApp? {
        guard liveScreenIsReal, targetOverride == nil else { return nil }
        let running = NSWorkspace.shared.runningApplications.compactMap { app -> ClaudeTurn.BehindApp? in
            guard app.activationPolicy == .regular, let name = app.localizedName, !isOffLimitsForAgents(name: name, bundleId: app.bundleIdentifier) else { return nil }
            return .init(pid: app.processIdentifier, name: name)
        }
        return Self.appNamed(in: text, of: running.map(\.name)).flatMap { name in running.first { $0.name == name } }
    }

    static func appNamed(in text: String, of names: [String]) -> String? {
        let said = " " + foldedWords(text).joined(separator: " ") + " "
        /// "Notatki" is said as "w Notatkach": all but the ending has to fit.
        func isSaid(_ name: String, after word: String = "") -> Bool {
            let words = foldedWords(name).joined(separator: " ")
            return said.contains("\(word) \(words) ") || words.count > 5 && !words.contains(" ") && said.contains("\(word) \(words.dropLast(1))")
        }
        let named = names.filter { isSaid($0) }
        guard named.count > 1 else { return named.first }
        // "W Finderze zmień nazwę pliku notatki.txt": the app is where the work is.
        for word in [" aplikacji", " w", " we", " in"] {
            let there = named.filter { isSaid($0, after: word) }
            if there.count == 1 { return there[0] }
        }
        return nil
    }

    /// The app the running request works in without being in front.
    var behindApp: ClaudeTurn.BehindApp? { runningClaudeTurn?.behind }

    /// For the person: the work goes on in an app they are not in.
    public var isWorkingBehind: Bool { behindApp.map { !isInFront($0.pid) } ?? false }

    /// It is to work behind and has no app yet: what the person does meanwhile is no
    /// takeover, unless it works in the app in front at this moment.
    var isOnItsWayBehind: Bool {
        guard let turn = runningClaudeTurn, turn.staysBehind, turn.behind == nil else { return false }
        return switch turn.current?.main {
        case nil, .open?, .openURL?: true
        default: false
        }
    }

    /// The control that gets the keys, by the app or by the control itself.
    var focusedForSteps: FocusedField? {
        let pid = behindApp?.pid ?? NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let target = pid.flatMap({ PirxCore.keyTarget(pid: $0, last: runningClaudeTurn?.touched?.ref?.element).element }) { return PirxCore.focusedField(of: target) }
        guard behindApp != nil else { return nil }
        guard let turn = runningClaudeTurn else { return nil }
        if let touched = turn.touched, let ref = touched.ref, AXActions.isInFocus(ref.element) { return PirxCore.field(of: touched) }
        guard let around = turn.around, AXActions.saysFocused(around) else { return nil }
        return PirxCore.field(of: Element(id: "", role: "AXTextArea", label: "", x: 0, y: 0, width: 0, height: 0, enabled: true, ref: AXRef(around)))
    }

    func isInFront(_ pid: Int32) -> Bool { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }

    /// Whether what is opened now must not come to the front.
    var opensBehind: Bool { runningClaudeTurn.map { $0.staysBehind || $0.behind != nil } ?? false }

    /// An app came to the front. When the person went there, the request goes
    /// on where it was; when they came back to it, it works in front again.
    public func appCameForward(_ pid: Int32) {
        // To the front or back again: either way it may have forgotten.
        if behindApp != nil { keyboardBehindIsStale(pid: pid) }
        // An app can answer the last step after the request is over.
        if let ended = withLock({ endedBehind }), ended.pid == pid, LiveClock.nowMs() - ended.atMs < 2000, LiveClock.nowMs() - lastSwitchByPersonMs > 1500,
            let theirs = ended.personApp, let app = NSRunningApplication(processIdentifier: theirs), !app.isTerminated {
            app.activate(from: .current)
            return
        }
        if LiveClock.nowMs() - lastSwitchByPersonMs < 1500 { notePress(in: pid) }
        guard liveScreenIsReal, targetOverride == nil, let active = activeRequest, let turn = active.claude, !turn.ended, pid != ownPid else { return }
        // Typing in another app takes nobody anywhere; a click or a shortcut can.
        let byPerson = LiveClock.nowMs() - lastSwitchByPersonMs < 1500
        if turn.behind?.pid == pid {
            // Some apps come forward by themselves when they get a click: the person keeps what they had.
            // Someone who has just moved the mouse, long after a step, went there by a gesture that nothing here sees.
            if !byPerson, turn.hasJustActed || LiveClock.nowMs() - lastPersonInput > 3000, let theirs = turn.personApp, let app = NSRunningApplication(processIdentifier: theirs), !app.isTerminated {
                BrainTrace.note("ODDAJĘ WIERZCH: \(app.localizedName ?? "?")", since: LiveClock.nowMs())
                app.activate(from: .current)
                return
            }
            turn.behind = nil
            return keyboardBehindEnds(unless: pid)
        }
        if turn.behind != nil { turn.personApp = pid }
        guard worksBehind, turn.behind == nil, turn.calibrates == nil, !turn.isSwitchingApps, let place = agentMemories.memory(of: brainToken).place,
            place.pid != pid, place.pid == turn.workedIn, NSRunningApplication(processIdentifier: place.pid)?.isTerminated == false,
            byPerson || !turn.isActing
        else { return }
        BrainTrace.note("W TLE: \(place.app)", since: LiveClock.nowMs())
        turn.behind = .init(pid: place.pid, name: place.app)
        turn.personApp = pid
        // The click or the key that took them there has paused it.
        active.withLock { ($0.personClicked, $0.userClicks) = (false, []) }
        resumeLiveRequest()
    }
}
