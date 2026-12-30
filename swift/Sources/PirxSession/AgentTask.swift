import AppKit
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// AgentTask — one step made by a coding agent
//
// The agent says exactly what to do, so nothing is planned here. The step runs
// like one of a person's request, with stricter rules: every app needs a
// click on Allow, risky steps are confirmed even when the person turned
// confirmations off for themselves, a spoken yes does not count (the agent
// could make the Mac say it), and some apps are off limits.
// ---------------------------------------------------------------------------

public struct AgentSettings: Equatable, Sendable {
    public enum Access: String, CaseIterable, Sendable {
        case look, act
    }

    public var isOn = false
    public var access: Access = .act
    /// Ask each connected agent for each app, whatever the person allowed for
    /// their own requests.
    public var asksForEachApp = true

    /// Agents may get pictures of windows, not only their text.
    public var takesPictures = false

    private static let picturesKey = "pirx.agentPictures"
    private static let onKey = "pirx.agents"
    private static let accessKey = "pirx.agentAccess"
    private static let asksKey = "pirx.agentsAskForEachApp"

    public init(
        isOn: Bool = false, access: Access = .act, asksForEachApp: Bool = true, takesPictures: Bool = false
    ) {
        self.takesPictures = takesPictures
        self.isOn = isOn
        self.access = access
        self.asksForEachApp = asksForEachApp
    }

    public static func load(from defaults: UserDefaults = .standard) -> AgentSettings {
        AgentSettings(
            isOn: defaults.bool(forKey: onKey),
            // Something unknown must not come out as the wider one.
            access: defaults.string(forKey: accessKey).map { Access(rawValue: $0) ?? .look } ?? .act,
            asksForEachApp: defaults.object(forKey: asksKey) as? Bool ?? true,
            takesPictures: defaults.bool(forKey: picturesKey)
        )
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(isOn, forKey: Self.onKey)
        defaults.set(access.rawValue, forKey: Self.accessKey)
        defaults.set(takesPictures, forKey: Self.picturesKey)
        defaults.set(asksForEachApp, forKey: Self.asksKey)
    }
}

/// A step for an agent, and what it leads to, for the agent that waits.
final class AgentTask: @unchecked Sendable {
    let client: String
    let asksForEachApp: Bool
    /// The step in words, for the person.
    let title: String
    let plan: [PlannedAction]
    /// What it is about: typing, not the click and the key before it.
    var main: PlannedAction { plan.first { if case .type = $0 { true } else { false } } ?? plan[0] }
    /// The app and window it is for.
    let target: TargetInfo
    let memory: AgentMemory
    /// Set before the step is handed on, and not changed after.
    nonisolated(unsafe) var gesture: ClickGesture?
    nonisolated(unsafe) var drop: Element?
    nonisolated(unsafe) var isRisky = false
    /// A click on a picture that lands on the check box of a list.
    nonisolated(unsafe) var selectsItem = false
    private let lock = NSLock()
    private var said: String?
    private var refused = false
    private var status: String?
    private var shownOnly = false
    private var isStopped = false
    private var waiting: CheckedContinuation<AgentReply, Never>?
    private var early: AgentReply?

    init(
        client: String, asksForEachApp: Bool, title: String, plan: [PlannedAction], target: TargetInfo,
        memory: AgentMemory
    ) {
        self.title = title
        self.plan = plan
        self.target = target
        self.memory = memory
        self.client = client
        self.asksForEachApp = asksForEachApp
    }

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    /// The agent no longer waits.
    var stopped: Bool {
        get { withLock { isStopped } }
        set { withLock { isStopped = newValue } }
    }

    func note(_ event: SessionEvent) {
        withLock {
            switch event {
            case .proposedAction(let action):
                refused = action.kind == .decline
                switch action.kind {
                case .answer: said = action.text
                case .decline: said = "Not done: \(action.text ?? "")"
                case .ask: said = "Not done: \(action.question ?? "")"
                default: said = nil
                }
            case .error(let message): status = message
            case .statusText(let text): status = text
            case .shownOnly: shownOnly = true
            default: break
            }
        }
    }

    func reply() async -> AgentReply {
        await withCheckedContinuation { continuation in
            let ready = withLock { () -> AgentReply? in
                if early == nil { waiting = continuation }
                return early
            }
            if let ready { continuation.resume(returning: ready) }
        }
    }

    /// What the agent hears when the person clicked something themselves
    /// during its step. Not what it was: that may be in an app the agent
    /// must not know of.
    static let personClickedNotice =
        "The person clicked something themselves during this step: `look` again before you go on."

    /// `changed` is false when the last step had no visible effect.
    func end(_ response: ResponseStatus, performed: [String], changed: Bool?, personClicked: Bool) {
        let result = withLock { () -> AgentReply in
            var parts = performed.isEmpty ? [] : ["Done: " + performed.map { $0.count > 200 ? $0.prefix(120) + "\u{2026}" + $0.suffix(60) : $0 }.joined(separator: "; ") + "."]
            if !performed.isEmpty, changed == false { parts.append(NOTHING_CHANGED) }
            if !performed.isEmpty, case .drag? = plan.last {
                parts.append(
                    "The mouse moved along the lines. Pirx cannot tell whether the app drew them: that needs a pen "
                        + "chosen in an open drawing toolbar. A `screenshot` shows it, if pictures are allowed."
                )
            }
            if let said, !said.isEmpty { parts.append(said) }
            if shownOnly { parts.append("Pirx showed the step to the person and did not do it.") }
            if response == .failed || (response == .cancelled && said == nil) {
                parts.append("Not finished: \(status ?? "stopped").")
            }
            if parts.isEmpty { parts.append("Nothing was done.") }
            if personClicked { parts.append(Self.personClickedNotice) }
            return AgentReply(parts.joined(separator: "\n"), isError: response != .completed || refused)
        }
        end(with: result)
    }

    func end(with reply: AgentReply) {
        let continuation = withLock { () -> CheckedContinuation<AgentReply, Never>? in
            guard early == nil else { return nil }
            early = reply
            defer { waiting = nil }
            return waiting
        }
        continuation?.resume(returning: reply)
    }
}

/// What an agent hears when its call cannot be done.
struct Refusal: Error {
    var text: String
    init(_ text: String) { self.text = text }
}

private let promptNotice = """
    macOS is asking the person for a password or a permission. Only they can answer it: wait until they have, then \
    try again.
    """

/// The id of a text of a window, as against one found in its picture.
let PAGE_TEXT = "text"
/// How a look answers that has found nothing.
let NOTHING_SAYS = ["Nothing in this window says", "Nothing in this page says"]
let NOTHING_CHANGED = "Nothing on the screen changed."

let PICTURE_WORDS = "Words in the picture of the window"

extension RealSession {
    /// Answer one call of a coding agent.
    public func answer(_ call: AgentCall, settings: AgentSettings) async -> AgentReply {
        guard settings.isOn else { return AgentReply("Coding agents are turned off in Pirx.", isError: true) }
        let memory = agentMemories.memory(of: call.session)
        switch call.tool {
        case .connect:
            // Open as long as the agent is there; hanging up cancels this.
            memory.connected = true
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(3600)) }
            agentMemories.forget(call.session, memory)
            return AgentReply("")
        case .consent, .show, .script, .select, .set, .steps, .wait, .files, .watch, .begin, .done, .handOver, .chooseFile, .saved, .accounts, .signIn, .newAccount, .confirm, .mail:
            return AgentReply("Unknown tool", isError: true)
        case .stop:
            return AgentReply(stopAgentTask() ? "Stopped." : "Nothing was running for a coding agent.")
        case .look:
            let reply = await look(at: call.app, find: call.find, all: call.all == true, memory: memory)
            // It can be in a part of a list that is scrolled away.
            guard call.find != nil, call.all != true, NOTHING_SAYS.contains(where: reply.text.contains) else { return reply }
            return await look(at: call.app, find: call.find, all: true, memory: memory)
        case .screenshot:
            guard settings.takesPictures else {
                return AgentReply(
                    "Pictures are turned off. The person can turn them on in Pirx, Settings \u{203A} Agents.", isError: true
                )
            }
            return await picture(of: call.app)
        case .click, .type, .press, .scroll, .drag, .open:
            guard settings.access == .act else {
                return AgentReply(
                    "The person lets coding agents read the screen only (Pirx, Settings \u{203A} Agents).", isError: true
                )
            }
            guard call.tool == .open && opensBehind || !isSystemPromptShowing() else { return AgentReply(promptNotice, isError: true) }
            let agent: AgentTask
            do {
                agent = try await step(for: call, settings: settings, memory: memory)
            } catch {
                return AgentReply((error as? Refusal)?.text ?? "\(error)", isError: true)
            }
            var reply = await run(agent)
            reply.what = agent.title
            return reply
        }
    }

    private func run(_ agent: AgentTask) async -> AgentReply {
        await withTaskCancellationHandler {
            if !submit(agent) {
                agent.end(with: AgentReply(
                    "Pirx is busy with another request. Try again when it has finished.", isError: true
                ))
            }
            if agent.stopped { stopAgentTask(agent) }
            return await withPlace(agent.reply(), of: agent)
        } onCancel: {
            agent.stopped = true
            stopAgentTask(agent)
        }
    }

    /// The reply with where the agent is now: saves it a look only to learn that.
    func withPlace(_ reply: AgentReply, of agent: AgentTask) async -> AgentReply {
        var reply = reply
        let target = await agentTarget()
        if let place = placeInFront(target) {
            reply.text += "\n" + place
            agent.memory.place = .init(pid: target.pid, app: target.appName)
        }
        if !reply.isError, let browser = browserBehind(target, after: agent.plan.first) {
            reply.text += "\nThe page is in \(browser.name), which is not in front: `open` \(browser.name) before you go on."
            // A key meant for the page must not go to the other app.
            agent.memory.place = .init(pid: browser.pid, app: browser.name)
        }
        return reply
    }

    /// What a call asks for, as steps on controls the agent was shown.
    func step(for call: AgentCall, settings: AgentSettings, memory: AgentMemory) async throws -> AgentTask {
        let front = await agentTarget()
        func inFront(_ place: AgentMemory.Place) throws {
            guard place.pid == front.pid else {
                throw Refusal("\(place.app) is not in front, \(mayName(front.appName, pid: front.pid) ? front.appName : "another app") is. Use `open` to go to \(place.app).")
            }
        }
        func control() throws -> Element? {
            guard let id = call.id?.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")), !id.isEmpty
            else { return nil }
            guard let control = memory.control(id) else {
                throw Refusal("There is no control \(id.prefix(20)). Call `look` for the ids.")
            }
            try inFront(control.place)
            return control.element
        }
        /// A key or a scroll goes to the app in front, whichever that is.
        func inKnownApp() throws {
            guard let place = memory.place else {
                throw Refusal("Call `look` or `open` first, so that it is clear which app this is for.")
            }
            try inFront(place)
        }

        let title: String
        let plan: [PlannedAction]
        var gesture: ClickGesture?
        var drop: Element?
        var selectsItem = false
        if call.tool == .click, call.kind != nil || call.holding?.isEmpty == false {
            guard let kind = ClickGesture.Kind(rawValue: call.kind ?? "single") else {
                throw Refusal("`kind` is \"double\", \"right\" or \"hover\".")
            }
            let held = call.holding.flatMap { $0.isEmpty ? nil : agentKeys($0 + "+a") }
            guard call.holding?.isEmpty != false || held != nil else { throw Refusal("Give `holding` such as \"cmd\" or \"cmd+shift\".") }
            gesture = ClickGesture(kind, modifiers: Set(held?.modifiers ?? []))
        }
        switch call.tool {
        case .click where call.id == nil && call.x != nil:
            try inKnownApp()
            guard let name = call.note?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
                throw Refusal("Say in `note` what is at that place.")
            }
            guard let point = place(of: call, pid: front.pid) else { throw Refusal("Give `x` and `y` from 0 to 1.") }
            // The name on the screen counts too: the model's own could be wrong.
            let found = screenProbeOverride == nil ? AXActions.clickedElement(at: point, ownPid: ownPid, in: front.pid) : nil
            selectsItem = found.map { namesListItem($0) } ?? false
            let there = found?.label
            let target = there.map { $0.caseInsensitiveCompare(name) == .orderedSame ? name : "\(name) (\($0))" } ?? name
            title = "Click \u{201C}\(target)\u{201D}"
            plan = [.clickPoint(x: point.x, y: point.y, target: target)]
        case .click:
            guard let element = try control() else { throw Refusal("Give the `id` of a control.") }
            guard element.enabled else {
                throw Refusal("\u{201C}\(element.label)\u{201D} is unavailable. Look again if that may have changed.")
            }
            if element.id == PAGE_TEXT, screenProbeOverride == nil, memory.toldCovered != element.label, let cover = AXActions.cover(on: element, pid: front.pid) {
                // Asked for once more, it is clicked: Pirx can be wrong about this.
                memory.toldCovered = element.label
                throw Refusal("Not done: another part of the page lies over \u{201C}\(element.label.prefix(60))\u{201D}" + (cover.isEmpty ? "" : ": \u{201C}\(cover)\u{201D}") + ". Answer or close that first. If nothing lies there, the page has moved: `look` again, then click.")
            }
            title = (element.menu == nil ? "Click" : "Choose") + " \u{201C}\(element.shownName)\u{201D}"
            // The words may be on a button that is called something else.
            let found = element.role == PLACE_ROLE && screenProbeOverride == nil
                ? AXActions.clickedElement(at: CGPoint(x: element.center.x, y: element.center.y), ownPid: ownPid, in: front.pid) : nil
            selectsItem = found.map { namesListItem($0) } ?? false
            let there = found?.label
            let name = there.map { $0.caseInsensitiveCompare(element.label) == .orderedSame ? element.label : "\(element.label) (\($0))" } ?? element.label
            plan = element.role == PLACE_ROLE
                ? [.clickPoint(x: element.center.x, y: element.center.y, target: name)]
                : [.click(element: element, x: element.center.x, y: element.center.y)]
        case .type:
            guard let element = try control() else { throw Refusal("Give the `id` of a field.") }
            // Typing goes into a control by clicking it, and a click on a button does more.
            guard fieldRoles.contains(element.role) || element.role == SECURE_TEXT_ROLE else {
                throw Refusal("\u{201C}\(element.label)\u{201D} is no text field." + (element.role.hasPrefix("AXDate") || element.role == "AXTimeField" ? " Use `set`, with \(DateParts.formats)." : ""))
            }
            let submits = call.submit == true
            if call.text?.isEmpty == true, element.role != SECURE_TEXT_ROLE {
                title = "Clear \u{201C}\(element.label)\u{201D}"
                plan = [
                    .click(element: element, x: element.center.x, y: element.center.y), .press(KeyCombo(modifiers: ["command"], key: "a")),
                    .press(KeyCombo(modifiers: [], key: "delete")),
                ] + (submits ? [.press(KeyCombo(modifiers: [], key: "return"))] : [])
                break
            }
            guard let text = call.text, !text.isEmpty, text.count <= 5000 else {
                throw Refusal("Give a `text` of up to 5000 characters.")
            }
            guard let text = agentText(text) else {
                throw Refusal("The text has control characters in it. Use `press` for keys.")
            }
            let shown = isSecret(element) || element.role == SECURE_TEXT_ROLE ? "a password" : "\u{201C}\(text.prefix(60))\(text.count > 60 ? "\u{2026}" : "")\u{201D}"
            title = "Type \(shown) in \u{201C}\(element.label)\u{201D}" + (submits ? " and press Return" : "")
            // The cursor has to be in the field before the keys that move it.
            let keys = ["end": "down", "all": "a"][call.at ?? ""]
            let place: [PlannedAction] = keys.map {
                [.click(element: element, x: element.center.x, y: element.center.y), .press(KeyCombo(modifiers: ["command"], key: $0))]
            } ?? []
            plan = place + [.type(text: text, into: element)]
                + (submits ? [.press(KeyCombo(modifiers: [], key: "return"))] : [])
        case .press:
            guard let combo = call.keys.flatMap(agentKeys) else {
                throw Refusal("Give `keys` such as \"return\", \"escape\", \"down\" or \"cmd+shift+t\".")
            }
            if let refusal = agentKeyRefusal(combo) { throw Refusal(refusal) }
            try inKnownApp()
            title = "Press \(combo.display)"
            plan = [.press(combo)]
        case .scroll:
            guard let direction = call.direction.flatMap({ Direction(rawValue: $0.lowercased()) }) else {
                throw Refusal("Give a `direction`: \"up\" or \"down\".")
            }
            let element = try control()
            if element == nil { try inKnownApp() }
            title = "Scroll \(direction.rawValue)"
            plan = [.scroll(direction: direction, amount: min(max(call.amount ?? 1, 1), 20), at: element)]
        case .drag where call.to != nil:
            guard let element = try control(), let to = call.to?.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")),
                let target = memory.control(to)
            else { throw Refusal("Give the ids of two controls, `id` and `to`.") }
            try inFront(target.place)
            drop = target.element
            title = "Drag \u{201C}\(element.shownName)\u{201D} onto \u{201C}\(target.element.shownName)\u{201D}"
            plan = [.drag(lines: [[CGPoint(x: 0.5, y: 0.5)]], on: element)]
        case .drag:
            // A drawing area often has no name to be told by: then it is the picture of the window that is drawn on.
            func window() -> Element? {
                workingWindowFrame(pid: pid_t(front.pid)).map { Element(id: "", role: PLACE_ROLE, label: "window", x: $0.minX, y: $0.minY, width: $0.width, height: $0.height, enabled: true) }
            }
            guard let element = try control() ?? (targetOverride == nil ? window() : nil) else { throw Refusal("Give the `id` of a control.") }
            guard let lines = call.lines.flatMap(agentLines) else {
                throw Refusal("Give `lines`: up to 200 lists of points, each [x, y] with numbers from 0 to 1, 4000 points in all.")
            }
            // Without a name of what is under it, a press on one spot would be a click that nobody was asked about.
            guard element.role != PLACE_ROLE || lines.allSatisfy({ line in line.contains { hypot(($0.x - line[0].x) * element.width, ($0.y - line[0].y) * element.height) > 8 } }) else {
                throw Refusal("Each line has to go somewhere. To press something use `click`.")
            }
            // The name of a drawing area is often on a strip above it, and all would end up in there.
            if let flat = Self.flatness(of: element, lines) { throw Refusal(flat) }
            title = "Draw \(lines.count) line\(lines.count == 1 ? "" : "s")"
            plan = [.drag(lines: lines, on: element)]
        case .open:
            (title, plan) = try opening(call)
        case .look, .screenshot, .stop, .connect, .consent, .show, .script, .select, .set, .steps, .wait, .files, .watch, .begin, .done, .handOver, .chooseFile, .saved, .accounts, .signIn, .newAccount, .confirm, .mail:
            throw Refusal("Nothing to do.")
        }
        let task = AgentTask(
            client: AgentCall.shownName(call.client), asksForEachApp: settings.asksForEachApp, title: title, plan: plan,
            target: front, memory: memory
        )
        (task.gesture, task.drop, task.isRisky, task.selectsItem) = (gesture, drop, call.risky == true, selectsItem)
        return task
    }

    /// Why these lines do not fit on it: they go across an element that is no more than a strip. Along a slider they do.
    static func flatness(of element: Element, _ lines: [[CGPoint]]) -> String? {
        let points = lines.flatMap { $0 }
        func spread(_ values: [CGFloat]) -> CGFloat { (values.max() ?? 0) - (values.min() ?? 0) }
        guard element.height < 16 && spread(points.map(\.y)) > 0.3 || element.width < 16 && spread(points.map(\.x)) > 0.3 else { return nil }
        return "\u{201C}\(element.label)\u{201D} is only \(Int(element.width)) \u{00D7} \(Int(element.height)) points, no area to draw on. Take a `screenshot` and leave out `id`: the lines then go across the picture of the window."
    }

    /// It happens after days: macOS shows the app and no longer knows its process. Nothing can be read or clicked then.
    private static func lost(_ name: String) -> Refusal {
        Refusal("macOS has lost track of \(name): it runs, but nothing can reach it. Ask the person to quit \(name) and open it again, or use another app.")
    }
    private static func checkProcess(of bundleId: String, name: String) throws {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
        if !running.isEmpty, running.allSatisfy({ $0.processIdentifier <= 0 }) { throw lost(name) }
    }

    private func opening(_ call: AgentCall) throws -> (String, [PlannedAction]) {
        func given(_ text: String?) -> String? {
            text.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        }
        switch (given(call.app), given(call.url)) {
        case (let name?, nil):
            let app: AppRef
            switch AppIndex.shared.resolve(name) {
            case .found(let found):
                app = found
            case .ambiguous(let several):
                throw Refusal("Several apps are called that: \(several.map(\.name).joined(separator: ", ")). Give the full name.")
            case .none:
                guard let running = Self.runningApp(named: name), let bundleId = running.bundleIdentifier else {
                    throw Refusal("There is no app called \u{201C}\(name.prefix(60))\u{201D} on this Mac.")
                }
                app = AppRef(bundleId: bundleId, name: running.localizedName ?? name, url: running.bundleURL?.absoluteString)
            }
            try Self.checkProcess(of: app.bundleId, name: app.name)
            return ("Open \(app.name)", [.open(app: app)])
        case (let name, let address?):
            guard let url = validateHTTPURL(address) else {
                throw Refusal("Only web addresses (http and https) can be opened.")
            }
            let browser = name.flatMap { AppIndex.shared.resolve($0).singleApp }
            if let name, browser == nil { throw Refusal("There is no single app called \u{201C}\(name.prefix(60))\u{201D} on this Mac.") }
            if let browser, let page = URL(string: url), !NSWorkspace.shared.urlsForApplications(toOpen: page).contains(where: {
                Bundle(url: $0)?.bundleIdentifier == browser.bundleId
            }) { throw Refusal("\(browser.name) is no browser.") }
            if let id = browser?.bundleId ?? URL(string: url).flatMap({ NSWorkspace.shared.urlForApplication(toOpen: $0) }).flatMap({ Bundle(url: $0)?.bundleIdentifier }) {
                try Self.checkProcess(of: id, name: browser?.name ?? "The browser")
            }
            return ("Open \(url)", [.openURL(url: url, browser: browser)])
        default:
            throw Refusal("Give `app`, `url` or both.")
        }
    }

    /// The app and window in front, as far as an agent may know them.
    private func placeInFront(_ target: TargetInfo) -> String? {
        let bundleId = NSRunningApplication(processIdentifier: target.pid)?.bundleIdentifier
        guard target.pid > 0, !keepsSecrets(name: target.appName, bundleId: bundleId) else { return nil }
        return (behindApp == nil ? "In front now: " : "Behind the person's app, in: ") + target.appName + (target.location.map { ", window \u{201C}\($0)\u{201D}" } ?? "") + "."
    }

    /// The app to read: the one called `name`, or the one in front.
    private func readable(_ name: String?, front: TargetInfo) throws -> TargetInfo {
        var target = front, isAskedFor = false
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let app = Self.runningApp(named: name) else { throw Refusal("No app called \u{201C}\(name.prefix(60))\u{201D} is running.") }
            guard app.processIdentifier > 0 else { throw Self.lost(app.localizedName ?? name) }
            isAskedFor = true
            target = TargetInfo(
                appName: app.localizedName ?? name, pid: app.processIdentifier,
                location: TargetReader.windowTitle(pid: app.processIdentifier)
            )
        }
        let bundleId = NSRunningApplication(processIdentifier: target.pid)?.bundleIdentifier
        guard !SystemPrompts.owns(bundleId: bundleId, name: target.appName) else { throw Refusal(promptNotice) }
        guard !liveSettings.isBlocked(bundleId: bundleId, name: target.appName) else { throw Refusal("The person has blocked \(isAskedFor ? target.appName : "the app in front") for Pirx.") }
        // Terminals and script editors: only the one in front, for a request of the person's own.
        guard !isOffLimitsForAgents(name: target.appName, bundleId: bundleId ?? "") || keepsSecrets(name: target.appName, bundleId: bundleId) || guest == nil && !isAskedFor else {
            throw Refusal("\(isAskedFor ? target.appName : "The app in front") is off limits.")
        }
        guard !keepsSecrets(name: target.appName, bundleId: bundleId) else {
            // An agent that did not ask for this app does not hear that it is in front.
            throw Refusal(isAskedFor
                ? "\(target.appName) holds passwords. Pirx does not read it for agents."
                : "Pirx does not read the app in front for agents. Use `open` to go to another one.")
        }
        return target
    }

    /// Words that only the picture of the window shows, each with an id to
    /// click. Read on this Mac; nil when there is nothing to add.
    func pictureText(_ picture: Data? = nil, pid: Int32, app: String, memory: AgentMemory, unless known: String = "") async -> String? {
        guard targetOverride == nil, CGPreflightScreenCaptureAccess(), let frame = workingWindowFrame(pid: pid_t(pid)),
            frame.width > 200, frame.height > 150
        else { return nil }
        var picture = picture
        if picture == nil { picture = await windowPicture(pid: pid_t(pid)) }
        guard let picture else { return nil }
        let place = AgentMemory.Place(pid: pid, app: app)
        let lines = await readPictureText(picture).filter { $0.text.count > 1 && !known.contains($0.text) }.prefix(120).map { line -> String in
            let element = Element(
                id: "", role: PLACE_ROLE, label: line.text, x: (frame.minX + line.frame.minX * frame.width).rounded(),
                y: (frame.minY + line.frame.minY * frame.height).rounded(), width: (line.frame.width * frame.width).rounded(),
                height: (line.frame.height * frame.height).rounded(), enabled: true
            )
            return "- [\(memory.id(of: element, in: place))] \u{201C}\(line.text)\u{201D}"
        }
        return lines.isEmpty ? nil : PICTURE_WORDS + ", top to bottom (click by id):\n" + lines.joined(separator: "\n")
    }

    /// The point on the screen for a place in the picture of the window.
    func place(of call: AgentCall, pid: Int32) -> CGPoint? {
        guard let x = call.x, let y = call.y, (0...1).contains(x), (0...1).contains(y),
            let frame = targetOverride == nil ? workingWindowFrame(pid: pid_t(pid)) : CGRect(x: 0, y: 0, width: 1000, height: 1000)
        else { return nil }
        return CGPoint(x: frame.minX + x * frame.width, y: frame.minY + y * frame.height)
    }

    func picture(of name: String?) async -> AgentReply {
        let target: TargetInfo
        do {
            target = try readable(name, front: await agentTarget())
        } catch {
            return AgentReply((error as? Refusal)?.text ?? "\(error)", isError: true)
        }
        guard CGPreflightScreenCaptureAccess() else {
            return AgentReply("Pirx has no Screen Recording permission. The person can give it in System Settings.", isError: true)
        }
        guard let picture = await windowPicture(pid: target.pid) else {
            return AgentReply("\(target.appName) shows no window.", isError: true)
        }
        var reply = AgentReply("The front window of \(target.appName).")
        reply.picture = picture
        return reply
    }

    private func look(at name: String?, find: String?, all: Bool, memory: AgentMemory) async -> AgentReply {
        let front = await agentTarget()
        let target: TargetInfo
        do {
            target = try readable(name, front: front)
        } catch {
            return AgentReply((error as? Refusal)?.text ?? "\(error)", isError: true)
        }
        guard let screen = await readWindow(target, wholeLists: all) else {
            return AgentReply("Pirx could not read \(target.appName).", isError: true)
        }
        // The title of a page that arrived in the meantime.
        let window = targetOverride == nil ? TargetReader.windowTitle(pid: target.pid) : target.location
        let place = AgentMemory.Place(pid: target.pid, app: target.appName)
        memory.place = place
        memory.beginLook()
        var notes = isSystemPromptShowing() ? [promptNotice] : []
        if target.pid != front.pid {
            notes.append(behindApp?.pid == target.pid
                ? "You work in \(target.appName) now, behind the app the person is in." : "Not in front: `open` \(target.appName) before you work in it.")
        }
        let searches = find?.contains { !$0.isWhitespace } == true
        return AgentReply(agentListing(
            app: target.appName, window: window, reading: screen.reading, find: find, isLoading: screen.isLoading,
            notes: notes, menuCommands: searches ? agentMenuCommands(pid: target.pid) : [],
            frame: targetOverride == nil ? workingWindowFrame(pid: target.pid) : nil,
            id: { memory.id(of: $0, in: place) },
            textId: !memory.namesTexts ? nil : { text, frame in
                memory.id(of: Element(
                    id: PAGE_TEXT, role: PLACE_ROLE, label: text, x: frame.minX, y: frame.minY, width: frame.width, height: frame.height, enabled: true
                ), in: place)
            },
            isWhole: all
        ))
    }

    private static func runningApp(
        named name: String, where isIncluded: (NSRunningApplication) -> Bool = { _ in true }
    ) -> NSRunningApplication? {
        let wanted = name.trimmingCharacters(in: .whitespaces).lowercased()
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && isIncluded($0) }
        return apps.first { $0.localizedName?.lowercased() == wanted }
            ?? apps.first { $0.localizedName?.lowercased().hasPrefix(wanted) == true }
            // "Notes" while the Mac speaks Polish and calls it "Notatki".
            ?? AppIndex.shared.resolve(wanted).singleApp.flatMap { app in apps.first { $0.bundleIdentifier == app.bundleId } }
    }
}

/// The lines of a listing that say a number or a name of the request, each with
/// the few around it: a row is several lines. Empty when that is no help.
func rowsNamed(in request: String, listing: String, limit: Int = 60) -> [String] {
    let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    let first = request.split(whereSeparator: \.isWhitespace).first.map(String.init)
    let names = request.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" }).map(String.init).filter { word in
        // The first word is a capital without being a name.
        word.count >= 3 && (word.contains(where: \.isNumber) || word.first?.isUppercase == true && word != first)
    }
    guard !names.isEmpty else { return [] }
    let lines = listing.components(separatedBy: "\n").drop { !$0.hasPrefix("Content (") }.dropFirst()
    let hits = lines.indices.filter { index in names.contains { lines[index].range(of: $0, options: options) != nil } }
    // In half of the list it would only be the list again.
    guard !hits.isEmpty, hits.count <= 10 else { return [] }
    var shown = IndexSet()
    let all = listing.components(separatedBy: "\n")
    for hit in hits { shown.insert(integersIn: rowAround(hit, in: all, before: 1, after: 5)) }
    return shown.prefix(limit).map { lines[$0] }
}
