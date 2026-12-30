import AppKit
import ApplicationServices
import Carbon.HIToolbox
import PirxCore

// ---------------------------------------------------------------------------
// Watching — see what the person clicks and types while they show something
//
// Only between "patrz, jak to robię" and "Gotowe". A click is over before
// anyone hears of it, and the button can be gone by then, so what is under the
// mouse and what the window has is read all the time, a little ahead. Letters
// are not looked at: what counts is what the field says in the end.
// ---------------------------------------------------------------------------

public final class LessonWatcher: @unchecked Sendable {
    public struct State: Sendable, Equatable {
        public var last = "", count = 0, problem: Lesson.Problem?, isWriting = false
        public init(last: String = "", count: Int = 0, problem: Lesson.Problem? = nil, isWriting: Bool = false) { (self.last, self.count, self.problem, self.isWriting) = (last, count, problem, isWriting) }
    }
    private struct Window { var pid: pid_t = 0, app = "", appName = "", isBrowser = false, reading = WindowReading(items: []), page: String?, texts: Set<String> = [], at = Date.distantPast }

    private typealias Hover = (at: CGPoint, control: Element?, pid: pid_t, when: Date)
    private let lock = NSLock(), queue = DispatchQueue(label: "pirx.lesson", qos: .userInitiated), hoverQueue = DispatchQueue(label: "pirx.lesson.hover", qos: .userInitiated)
    private var lesson = Lesson(), window = Window(), hover: Hover?
    private var monitors: [Any] = [], timers: [DispatchSourceTimer] = []
    /// Letters typed since the field was read last.
    private var lastKeys = "", unread = "", checksAfter: (when: Date, texts: Set<String>)?, hasPanel = false, panelSince = Date.distantPast, chosen: String?, pageSince: (String, Date)?, finderClick: Date?
    private var hasEnded = false, state = State()
    private let mayWatch: @Sendable (String, String) -> Bool
    public var changed: (@Sendable (State) -> Void)?

    /// `mayWatch`: the name and bundle id of an app the person has not blocked.
    public init(mayWatch: @escaping @Sendable (String, String) -> Bool) { self.mayWatch = mayWatch }

    @MainActor public func start() {
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .keyDown]) { [weak self] event in
                guard let self, event.cgEvent?.getIntegerValueField(.eventSourceUserData) != PIRX_EVENT_TAG else { return }
                let front = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
                let point = event.cgEvent?.location ?? .zero, times = event.type == .keyDown ? 0 : event.clickCount, flags = event.modifierFlags
                switch event.type {
                case .leftMouseDown:
                    // What was there at this moment: by the time it is looked at, the pointer is elsewhere.
                    let ahead = lock.withLock { self.hover }
                    // macOS tells of the click that brings a window forward twice, a few milliseconds apart. A second click of a hand has the count 2.
                    guard times > 1 || self.down != point || event.timestamp - self.downAt > 0.1 else { return }
                    (self.down, self.downAt) = (point, event.timestamp)
                    let when = Date()
                    queue.async { self.clicked(at: point, when: when, ahead: ahead, times: times, flags: flags) }
                case .leftMouseUp: if let down = self.down, hypot(down.x - point.x, down.y - point.y) > 12 { queue.async { self.dragged(from: down, to: point) } }
                case .rightMouseDown: queue.async { self.edit { $0.fail(.rightClick) } }
                default:
                    let code = Int(event.keyCode), letters = event.characters ?? "", plain = event.charactersIgnoringModifiers ?? ""
                    queue.async { self.pressed(code, in: front, letters: letters, plain: plain, flags: flags) }
                }
            },
        ].compactMap { $0 }
        timers = [(queue, 0.25, { [weak self] in self?.look() }), (hoverQueue, 0.07, { [weak self] in self?.point() })].map { queue, seconds, work in
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now(), repeating: seconds)
            timer.setEventHandler(handler: work)
            timer.resume()
            return timer
        }
    }
    @MainActor private var down: CGPoint?
    @MainActor private var downAt = 0.0

    /// What was shown. The window is read once more: the last thing can be a text that was just typed.
    @MainActor public func stop() async -> Lesson {
        monitors.forEach(NSEvent.removeMonitor)
        timers.forEach { $0.cancel() }
        (monitors, timers) = ([], [])
        return await withCheckedContinuation { done in
            queue.async { [self] in
                // What waits here was still a part of it.
                readField()
                hasEnded = true
                settle()
                edit { $0.finish() }
                done.resume(returning: lock.withLock { lesson })
            }
        }
    }

    @MainActor public func cancel() {
        monitors.forEach(NSEvent.removeMonitor)
        timers.forEach { $0.cancel() }
        (monitors, timers) = ([], [])
        queue.async { self.hasEnded = true }
    }

    private func edit(_ body: (inout Lesson) -> Void) {
        let (state, isNew) = lock.withLock { () -> (State, Bool) in
            let before = state
            body(&lesson)
            state = State(last: lesson.steps.last?.words ?? "", count: lesson.count, problem: lesson.problem, isWriting: lesson.field != nil)
            return (state, state != before)
        }
        if isNew {
            if let problem = state.problem { BrainTrace.note("  POKAZ nie powtórzę: \(problem)", since: LiveClock.nowMs()) }
            changed?(state)
        }
    }

    // MARK: A little ahead

    private func point() {
        let at = CGEvent(source: nil)?.location ?? .zero, last = lock.withLock { hover }
        // A menu opens under a mouse that stands still.
        if let last, last.at == at, -last.when.timeIntervalSinceNow < 0.4 { return }
        let found = pointed(at: at)
        lock.withLock { hover = (at, found?.element, found?.pid ?? 0, Date()) }
    }

    /// A browser first answers from what the page was a moment ago, and only then looks.
    private func pointed(at point: CGPoint) -> PointedControl? {
        var found: PointedControl?
        for round in 0..<3 {
            if round > 0 { usleep(20_000) }
            let now = pointedControl(at: point, ownPid: getpid())
            if let now, let before = found, now.element.label == before.element.label, now.element.role == before.element.role { return now }
            found = now
        }
        return found
    }

    private func look() {
        guard let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid() else { return }
        let id = front.bundleIdentifier ?? "", name = front.localizedName ?? "", pid = front.processIdentifier
        guard !isOffLimitsForAgents(name: name, bundleId: id), mayWatch(name, id) else { return window = Window() }
        if window.pid != pid { edit { $0.leaveField() } }
        watchPanel(pid: pid, app: id)
        guard !hasPanel else { return }
        // macOS tells nobody about the keys that go into a password. With ⌘Tab or Tab one gets there without a click, so the field is looked for.
        if IsSecureEventInputEnabled(), lock.withLock({ lesson.count > 0 || lesson.field != nil }), let field = focused(), field.element.role == SECURE_TEXT_ROLE { edit { $0.enter(field) } }
        readField()
        // While a menu is open the app answers nobody.
        guard lock.withLock({ hover?.control?.role.hasPrefix("AXMenu") != true || hover?.control?.role == "AXMenuButton" }) else { return }
        let isDue = checksAfter.map { $0.when < Date() } ?? false
        guard window.pid != pid || isDue || -window.at.timeIntervalSinceNow > 0.7 else { return }
        read(pid: pid, app: id, name: name)
    }

    private func read(pid: pid_t, app: String, name: String) {
        guard let tree = try? liveTree(frontPid: pid) else { return }
        let reading = readWindow(pid: pid, elements: tree.elements, budgetMs: 600), isBrowser = isBrowserApp(name)
        var texts: Set<String> = []
        for item in reading.items {
            switch item {
            case .text(let text, _): texts.insert(text)
            case .control(let element, let value): texts.insert("\(element.role)\(element.label)\(value ?? "")\(element.on.map(String.init) ?? "")")
            }
        }
        let page = isBrowser ? workingWindow(of: pid).flatMap { pageURL(in: $0) }?.absoluteString : nil
        window = Window(pid: pid, app: app, appName: name, isBrowser: isBrowser, reading: reading, page: page, texts: texts, at: Date())
        settle()
        if let checks = checksAfter, checks.when < Date() {
            if checks.texts == texts { edit { $0.nothingChanged() } } else { edit { $0.missedSomething() } }
            checksAfter = nil
        }
        if !isBrowser, app != "com.apple.finder", let file = workingWindow(of: pid).flatMap({ axText($0.element, "AXDocument") }).flatMap(URL.init(string:)), file.isFileURL, !file.hasDirectoryPath {
            // The double click in Finder has led here.
            if let click = finderClick, -click.timeIntervalSinceNow < 6 { edit { $0.openedDocument(file.path, appName: name) } }
            finderClick = nil
            edit { $0.isAt(document: file.path, app: app, appName: name) }
        }
    }

    /// The address of the page once it has stood still for a moment: links go through others on the way.
    private func settle() {
        guard window.isBrowser, let page = window.page else { return }
        if pageSince?.0 != page { pageSince = (page, Date()) }
        guard lock.withLock({ !lesson.leavesPage || lesson.count == 0 }) || -(pageSince?.1.timeIntervalSinceNow ?? 0) > 0.6 || hasEnded else { return }
        let (app, name) = (window.app, window.appName)
        edit { $0.shows(page, app: app, appName: name) }
    }

    // MARK: What was done

    private func clicked(at point: CGPoint, when: Date, ahead: Hover?, times: Int, flags: NSEvent.ModifierFlags) {
        // A click in the window for files is about the file. The one that opened it can be heard of only after it.
        guard !hasEnded, !hasPanel || when < panelSince else { return }
        // The first of them was noted already.
        lastKeys = ""
        if times > 1 {
            if window.app == "com.apple.finder" { finderClick = Date() }
            return edit { $0.again(times: times) }
        }
        readField()
        var control = ahead.flatMap { hypot($0.at.x - point.x, $0.at.y - point.y) < 6 ? $0.control : nil }, pid = ahead?.pid ?? 0
        if control == nil {
            let now = pointed(at: point)
            (control, pid) = (now?.element, now?.pid ?? 0)
        }
        // Not everything answers for its place, such as the button for a file: then the smallest one the window has there.
        if control == nil, -window.at.timeIntervalSinceNow < 4 {
            let there = window.reading.controls.map(\.element).filter { $0.width > 0 && CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height).contains(point) }
            (control, pid) = (there.min { $0.width * $0.height < $1.width * $1.height }, window.pid)
        }
        if let id = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier, id.contains("openAndSavePanelService") { return }
        guard let control, let app = NSRunningApplication(processIdentifier: pid), let id = app.bundleIdentifier, let name = app.localizedName, !isOffLimitsForAgents(name: name, bundleId: id), mayWatch(name, id) else {
            BrainTrace.note("  POKAZ klik bez elementu, punkt \(point)", since: LiveClock.nowMs())
            edit { $0.click(nil) }
            return checksAfter = (Date().addingTimeInterval(1), window.texts)
        }
        var seen = known(control, pid: pid, app: id, name: name)
        // As it was before the click; the window may have been read after it.
        if let on = ahead?.control?.on, ahead?.control?.role == seen.element.role { seen.element.on = on }
        let held = [(NSEvent.ModifierFlags.command, "cmd"), (.shift, "shift"), (.option, "option")].filter { flags.contains($0.0) }.map(\.1).joined(separator: "+")
        unread = ""
        BrainTrace.note("  POKAZ klik \(seen.element.role) „\(seen.element.label)” z góry: \(ahead?.control?.label ?? "-") \(ahead.map { Int(-$0.when.timeIntervalSinceNow * 1000) } ?? -1) ms, punkt \(point), ramka \(seen.element.x),\(seen.element.y) \(seen.element.width)×\(seen.element.height)", since: LiveClock.nowMs())
        edit { $0.click(seen, times: times, holding: held.isEmpty ? nil : held) }
        checksAfter = (Date().addingTimeInterval(1), window.texts)
    }

    private func dragged(from: CGPoint, to: CGPoint) {
        // Words are marked and windows moved that way too, and those need no step.
        let control = lock.withLock { hover?.control }
        guard !hasPanel, let control, !fieldRoles.contains(control.role), !["AXScrollBar", "AXValueIndicator", "AXSplitter"].contains(control.role) else { return }
        let box = CGRect(x: control.x, y: control.y, width: control.width, height: control.height)
        if !box.contains(from) || !box.contains(to) { edit { $0.fail(.drag) } }
    }

    private func pressed(_ code: Int, in front: pid_t, letters: String, plain: String, flags: NSEvent.ModifierFlags) {
        guard !hasEnded, !hasPanel else { return }
        // The person has only just come to another app.
        if window.pid != front { look() }
        guard window.pid != 0, window.pid == front else { return }
        let keys = Self.keys(code, plain: plain, flags: flags), (app, isBrowser) = (window.app, window.isBrowser)
        guard let keys else {
            // A letter: which field it goes to is known by the first one.
            if lock.withLock({ lesson.field == nil && lesson.list == nil }), var field = focused() {
                // It has the letter already by now, and that one is new as well.
                if field.isOnly, let now = field.value, !letters.isEmpty, now.hasSuffix(letters) { field.value = String(now.dropLast(letters.count)) }
                edit { $0.enter(field) }
            }
            if lock.withLock({ lesson.field == nil && lesson.list == nil }) {
                edit { $0.typedNowhere() }
                checksAfter = (Date().addingTimeInterval(1), window.texts)
                return
            }
            unread += letters
            return
        }
        let isIn = lock.withLock { lesson.field }, before = lastKeys
        lastKeys = keys
        if keys == "cmd+c", before == "cmd+a", let all = isIn ?? focused() {
            readField()
            return edit { $0.copyAll(of: all, app: app) }
        }
        if keys == "tab" || keys == "shift+tab" {
            readField()
            return edit { $0.leaveField() }
        }
        // Moving about and mending in a field: what it says in the end is what counts.
        let bare = keys.split(separator: "+").last.map(String.init) ?? "", mends = ["left", "right", "up", "down", "delete", "home", "end", "forwarddelete", "pageup", "pagedown"].contains(bare) || ["cmd+a", "cmd+z", "cmd+shift+z"].contains(keys)
        if isIn != nil || focused() != nil, mends || keys == "cmd+v" && !lock.withLock({ lesson.copies }) || ["cmd+c"].contains(keys) && isIn != nil {
            if isIn == nil, let field = focused() { edit { $0.enter(field) } }
            return unread = ""
        }
        if keys == "return", let isIn {
            readField()
            // In a longer text it is a new line, unless the field is sent and empty by it.
            if isIn.element.role == "AXTextArea" {
                let said = lock.withLock { lesson.text }
                usleep(350_000)
                let now = isIn.element.ref.flatMap { axText($0.element, "AXValue") } ?? ""
                if now.count >= said.count, !said.isEmpty { return unread = "" }
            }
        }
        if keys == "cmd+tab" || keys == "cmd+space" { return edit { $0.leaveField() } }
        readField()
        edit { $0.press(keys, app: app, isBrowser: isBrowser) }
        checksAfter = (Date().addingTimeInterval(1), window.texts)
    }

    /// What the field says now. Letters typed a moment ago may not have come to it yet, or it is gone with its page.
    private func readField() {
        if let list = lock.withLock({ lesson.list }), let ref = list.element.ref, let said = axText(ref.element, "AXValue"), !said.isEmpty { edit { $0.listSays(said) } }
        guard let field = lock.withLock({ lesson.field }), let ref = field.element.ref else { return }
        if ["AXDateField", "AXTimeField", "AXDateTimeArea"].contains(field.element.role) {
            if let said = dateSaid(ref) { edit { $0.says(said) } }
            return
        }
        if let now = axText(ref.element, "AXValue") {
            unread = ""
            // A form that was sent is empty at once.
            if !now.isEmpty || lock.withLock({ lesson.text.count < 2 }) { edit { $0.says(now) } }
        } else if !unread.isEmpty {
            let said = lock.withLock { lesson.text } + unread
            unread = ""
            edit { $0.says(said) }
        }
    }

    private func focused() -> SeenControl? {
        guard window.pid != 0, let element = axElement(AXUIElementCreateApplication(window.pid), "AXFocusedUIElement") else { return nil }
        let role = axText(element, "AXRole") ?? "", isSecret = isSecureField(role: role, subrole: axText(element, "AXSubrole"))
        guard isSecret || fieldRoles.contains(role) else { return nil }
        return known(Element(id: "", role: isSecret ? SECURE_TEXT_ROLE : role, label: "", x: 0, y: 0, width: 0, height: 0, enabled: true, ref: AXRef(element)), pid: window.pid, app: window.app, name: window.appName)
    }

    /// The control as the reading of the window names it, since that is how it is looked for next time.
    private func known(_ control: Element, pid: pid_t, app: String, name: String) -> SeenControl {
        var control = control
        // The day in a date, the words on a list: the whole of it is what counts.
        let around = control.ref.map { AXActions.around($0.element, upTo: 5) } ?? []
        let controls = window.pid == pid ? window.reading.controls : []
        func same(_ element: AXUIElement) -> (index: Int, element: Element)? { controls.first { $0.element.ref.map { CFEqual($0.element, element) } ?? false } }
        let date = around.first { ["AXDateField", "AXTimeField", "AXDateTimeArea"].contains(axText($0, "AXRole") ?? "") }
        let there = date.flatMap(same) ?? control.ref.flatMap { same($0.element) } ?? (control.role.hasPrefix("AXMenu") ? nil : around.lazy.compactMap(same).first)
        var seen = SeenControl(element: control, app: app, appName: name)
        if let there {
            control = there.element
            seen.element = control
            if case .control(_, let value) = window.reading.items[there.index] { seen.value = value }
            seen.namesakes = controls.filter { $0.element.role == control.role && $0.element.label == control.label && $0.element.menu == nil }.count
            seen.isInRow = ["AXButton", "AXLink", "AXCheckBox"].contains(control.role) && window.reading.rowStarts.contains { $0 <= there.index }
            if seen.namesakes > 1 || seen.isInRow {
                // A text no other row has.
                let others = controls.filter { $0.index != there.index && $0.element.role == control.role && $0.element.label == control.label }.flatMap { window.reading.texts(inRowOf: $0.index) }
                seen.row = window.reading.texts(inRowOf: there.index).first { $0.count > 1 && $0.count < 80 && !others.contains($0) && $0 != control.label }
            }
        } else if control.role == "AXMenuItem", let menu = control.ref.flatMap({ Self.menuPath(of: $0.element) }) {
            seen.element.menu = menu
        }
        // Whatever the reading calls it: a field for a password says so itself.
        if let ref = control.ref, isSecureField(role: control.role, subrole: axText(ref.element, "AXSubrole")) {
            seen.element.role = SECURE_TEXT_ROLE
            seen.value = nil
            return seen
        }
        if fieldRoles.contains(control.role) {
            seen.isOnly = AXActions.isNamedByContent(control) || control.label.isEmpty && AXActions.hasNoName(control)
            seen.isList = !AXActions.isTextField(control)
            if seen.value == nil { seen.value = control.ref.flatMap { axText($0.element, "AXValue") } }
        }
        // By the reading: an app that has just opened a window for files answers nothing.
        seen.isInPage = there.map { window.reading.aroundPage.isEmpty ? isInWebArea(control) : !window.reading.aroundPage.contains($0.index) } ?? isInWebArea(control)
        seen.isInBrowser = isBrowserApp(name)
        return seen
    }

    /// "Plik", "Otwórz ostatnie" for a command of the menu bar; nil for one of another menu.
    private static func menuPath(of item: AXUIElement) -> [String]? {
        var path: [String] = []
        for element in AXActions.around(item, upTo: 12) {
            switch axText(element, "AXRole") {
            case "AXMenuItem", "AXMenuBarItem": path.insert(axText(element, "AXTitle") ?? "", at: 0)
            case "AXMenuBar": return path
            default: continue
            }
        }
        return nil
    }

    // MARK: The window for files

    private func watchPanel(pid: pid_t, app: String) {
        guard hasPanel || checksAfter != nil else { return }
        guard let panel = FilePanel(of: pid, in: []) else {
            guard hasPanel else { return }
            hasPanel = false
            let file = chosen
            chosen = nil
            // Closed without choosing changes nothing.
            if let file { edit { $0.chose(file: file, app: app) } }
            return
        }
        if !hasPanel { (hasPanel, panelSince) = (true, Date()) }
        if panel.saves { return edit { $0.fail(.saving) } }
        if let name = panel.selectedFile() { chosen = name }
    }

    // MARK: Small things

    private func dateSaid(_ ref: AXRef) -> String? {
        guard let tree = try? liveTree(frontPid: window.pid) else { return nil }
        for item in readWindow(pid: window.pid, elements: tree.elements, budgetMs: 400).items {
            if case .control(let element, let value) = item, let one = element.ref, CFEqual(one.element, ref.element) { return value }
        }
        return nil
    }

    /// "cmd+s", "return"; nil for a letter.
    static func keys(_ code: Int, plain: String, flags: NSEvent.ModifierFlags) -> String? {
        let named = [kVK_Return: "return", kVK_ANSI_KeypadEnter: "return", kVK_Tab: "tab", kVK_Escape: "escape", kVK_Delete: "delete", kVK_ForwardDelete: "forwarddelete", kVK_LeftArrow: "left", kVK_RightArrow: "right", kVK_UpArrow: "up",
            kVK_DownArrow: "down", kVK_Home: "home", kVK_End: "end", kVK_PageUp: "pageup", kVK_PageDown: "pagedown"]
        let held = [(NSEvent.ModifierFlags.command, "cmd"), (.control, "ctrl"), (.option, "option"), (.shift, "shift")].filter { flags.contains($0.0) }.map(\.1)
        if let name = named[code] { return (held + [name]).joined(separator: "+") }
        guard flags.contains(.command) || flags.contains(.control), let letter = plain.lowercased().first else { return nil }
        return (held + [letter == " " ? "space" : String(letter)]).joined(separator: "+")
    }
}

private func axText(_ element: AXUIElement, _ name: String) -> String? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value as? String ?? (value as? URL)?.absoluteString
}
private func axElement(_ element: AXUIElement, _ name: String) -> AXUIElement? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return unsafeDowncast(value, to: AXUIElement.self)
}
