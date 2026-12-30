import AppKit
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// ClaudeTurn — the person's own request, planned by Claude
//
// Claude calls a tool; the call waits here until the request's live loop has
// done the step with all its checks, questions and pauses, and is then
// answered with what happened.
// ---------------------------------------------------------------------------

final class ClaudeTurn: @unchecked Sendable {
    enum Next: Sendable {
        case step(AgentTask)
        case finished(String)
        case failed(String)
        /// A saved request got this far without the model.
        case replayed(done: Int)
        case ended
    }

    /// The app or site the request began in.
    var startPlace: String?
    /// The part of the screen the person marked and asks about.
    var fragment: Data?
    /// How the request was done before; set while it is done that way again.
    var recipe: Recipe?
    var sent: SentAway {
        get { lock.withLock { sentValue } }
        set { lock.withLock { sentValue = newValue } }
    }
    private var sentValue = SentAway()
    /// The steps come from a recipe and no model is asked: Pirx reads the windows for itself.
    var followsRecipe: Bool {
        get { lock.withLock { followsValue } }
        set { lock.withLock { followsValue = newValue } }
    }
    private var followsValue = false
    private var useValue = BrainUse(), modelSteps = 0, granted = 0, refusals = 0, stopsHere = false
    var use: BrainUse {
        get { lock.withLock { useValue } }
        set { lock.withLock { useValue = newValue } }
    }
    /// Counts a step of the model. nil: go on; otherwise how many there were when it is time to ask.
    func countStep(limit: Int) -> Int? {
        lock.withLock {
            modelSteps += 1
            return limit > 0 && modelSteps > limit * (granted + 1) ? modelSteps - 1 : nil
        }
    }
    func countRefusal() -> Int { lock.withLock { refusals += 1; return refusals } }
    func grantMore() { lock.withLock { granted += 1 } }
    /// The person has said that this is enough.
    var isEnough: Bool {
        get { lock.withLock { stopsHere } }
        set { lock.withLock { stopsHere = newValue } }
    }
    static let enough = AgentReply("The person wants you to stop here. Take no further step: say in one or two sentences what is done and what is left.", isError: true)
    static let enoughAlone = AgentReply("This request runs at a set time and has taken as many steps as the person allows. Take no further step: say in one or two sentences what is done and what is left.", isError: true)
    /// The saved request this is, with what fills its gaps.
    var form: SavedForm?
    private var addedInReplay: [String]?
    /// So many steps of the known way were right; the model has to add to them, or there is nothing to mend it with.
    var mendsFrom: Int?
    /// Why the known way stopped: `lost` when a step was not begun, because what it needs is gone; `still` when it was done and nothing was seen of it.
    enum WayStop { case lost, still }
    var wayStop: WayStop?
    func beginReplay() { lock.withLock { addedInReplay = [] } }
    /// Nobody plans during a replay, so what the person adds is kept for the model.
    func addToReplay(_ text: String) -> Bool {
        lock.withLock {
            guard addedInReplay != nil else { return false }
            addedInReplay?.append(text)
            return true
        }
    }
    func endReplay() -> [String] {
        lock.withLock {
            defer { addedInReplay = nil }
            return addedInReplay ?? []
        }
    }

    private let lock = NSLock()
    private var queue: [Next] = []
    private var waiter: CheckedContinuation<Next, Never>?
    private var isEnded = false
    private var running: AgentTask?
    private var doneSteps: [Step] = []
    private var shown: [Substring] = []
    private var tools: Set<String> = []
    private var failedAt = -1000.0

    var failedAtMs: Double {
        get { lock.withLock { failedAt } }
        set { lock.withLock { (failedAt, failures) = (newValue, failures + 1) } }
    }
    private var inBatch = false
    /// More steps follow at once: this one need not be waited out.
    var isInBatch: Bool {
        get { lock.withLock { inBatch } }
        set { lock.withLock { inBatch = newValue } }
    }
    /// Steps that did not work.
    private(set) var failures = 0
    /// The app of the last step.
    private var lastPid: Int32 = 0
    var workedIn: Int32 {
        get { lock.withLock { lastPid } }
        set { lock.withLock { lastPid = newValue } }
    }

    struct BehindApp: Equatable, Sendable { var pid: Int32, name: String }
    private var behindApp: BehindApp?
    /// The app the work goes on in while the person is in another one; nil: the one in front.
    var behind: BehindApp? {
        get { lock.withLock { behindApp } }
        set {
            let front = newValue == nil ? nil : NSWorkspace.shared.frontmostApplication?.processIdentifier
            lock.withLock {
                behindApp = newValue
                if theirApp == nil, front != newValue?.pid { theirApp = front }
            }
        }
    }
    /// The app the person is in meanwhile.
    var personApp: Int32? {
        get { lock.withLock { theirApp } }
        set { lock.withLock { theirApp = newValue } }
    }
    private var theirApp: Int32?
    /// What was clicked or had text selected last: an app behind may not name the control with the focus.
    var touched: Element? {
        get { lock.withLock { lastTouched } }
        set {
            let around = newValue?.ref.flatMap { AXActions.field(around: $0.element) ?? (newValue?.role == "AXTextArea" ? $0.element : nil) }
            lock.withLock { (lastTouched, lastAround) = (newValue, around ?? lastAround) }
        }
    }
    /// What was typed last does not stand in its field as it was given.
    var typedOtherwise: Bool {
        get { lock.withLock { otherwise } }
        set { lock.withLock { otherwise = newValue } }
    }
    private var otherwise = false
    /// The document it is a line of: that stays when the line goes.
    var around: AXUIElement? { lock.withLock { lastAround } }
    private var lastTouched: Element?
    private var lastAround: AXUIElement?
    /// When the model said or did something last, and how many of its calls are being answered.
    private var heardMs = LiveClock.nowMs(), calls = 0
    var heardAtMs: Double { lock.withLock { heardMs } }
    func heard() { lock.withLock { heardMs = LiveClock.nowMs() } }
    func beginCall() { lock.withLock { calls += 1 } }
    func endCall() { lock.withLock { (calls, heardMs) = (calls - 1, LiveClock.nowMs()) } }
    var isWaitingForModel: Bool { lock.withLock { calls == 0 && running == nil } && !isHeld }
    /// The person wants to see the plan: nothing is done.
    var onlyPlans = false
    /// The person asked for that from the start: nothing comes to the front.
    var staysBehind = false
    private var actedAtMs = -10_000.0
    /// A step runs or has only just ended: another app in front can be its doing.
    /// Apps answer a click a moment later.
    var hasJustActed: Bool { lock.withLock { running != nil || LiveClock.nowMs() - actedAtMs < 2000 } }
    var isActing: Bool { lock.withLock { running != nil || LiveClock.nowMs() - actedAtMs < 700 } }
    var isSwitchingApps: Bool {
        switch current?.plan.first {
        case .open, .openURL: true
        default: isOpening
        }
    }
    /// A document or a script brings an app to the front, which is no step of the live loop.
    var isOpening: Bool {
        get { lock.withLock { opening } }
        set { lock.withLock { (opening, actedAtMs) = (newValue, LiveClock.nowMs()) } }
    }
    private var opening = false

    /// Steps that worked, for a saved request; nil when they cannot be done again.
    private var recorded: [Recipe.Step]?
    private var records = false
    var isRecording: Bool { lock.withLock { records && !holds } }
    private var holds = false
    /// The clicks inside one larger step are not steps of their own.
    var holdsRecording: Bool {
        get { lock.withLock { holds } }
        set { lock.withLock { holds = newValue } }
    }
    func startRecording() { lock.withLock { (records, recorded) = (true, []) } }
    func stopRecording() { lock.withLock { (records, recorded) = (false, nil) } }
    func record(_ step: Recipe.Step) { lock.withLock { recorded?.append(step) } }
    var recipeSteps: [Recipe.Step] { lock.withLock { recorded ?? [] } }

    private var tried: [String: Int] = [:]
    /// The same step in a window that says the same as before: it did nothing then.
    func isLoop(_ step: String) -> Bool {
        lock.withLock {
            let key = "\(step)|\(shown.joined(separator: "\n").hashValue)"
            tried[key, default: 0] += 1
            return tried[key, default: 0] > 3
        }
    }

    /// Something came of it after all: the same button may be meant again, as for the next file.
    func forgetTries() { lock.withLock { tried = [:] } }

    private var acted = 0, unread = false
    /// A step has changed something; `false`: the result was looked at.
    func noteActed(_ hasActed: Bool = true) { lock.withLock { (acted, unread) = (acted + (hasActed ? 1 : 0), hasActed) } }
    /// After long work nobody has looked at how it ended. Said once.
    /// Many steps of one call are less to check than as many calls.
    func countAsOne(of steps: Int) { lock.withLock { acted = max(1, acted - steps + max(1, steps / 5)) } }

    func endsUnread() -> Int? {
        lock.withLock {
            defer { unread = false }
            return unread && acted >= Self.longWork ? acted : nil
        }
    }
    static let longWork = 10

    /// Whether the window says what it said when it was read last.
    func isSame(_ listing: String) -> Bool {
        // The words of the picture are read only now and then, and not the same each time.
        func parts(_ lines: [Substring]) -> (ArraySlice<Substring>, ArraySlice<Substring>) {
            let end = lines.firstIndex { $0.hasPrefix(PICTURE_WORDS) } ?? lines.endIndex
            return (lines[..<end], lines[end...])
        }
        let (before, now) = (parts(lock.withLock { shown }), parts(listing.split(separator: "\n")))
        return !before.0.isEmpty && before.0 == now.0 && (before.1.isEmpty || now.1.isEmpty || before.1 == now.1)
    }

    /// Whether anything in it but the name of the window is new.
    func hasNews(_ listing: String) -> Bool {
        func told(_ lines: [Substring]) -> Set<Substring> { Set(lines.prefix { !$0.hasPrefix(PICTURE_WORDS) }) }
        let known = told(lock.withLock { shown }), lines = told(listing.split(separator: "\n"))
        return lines != known
    }

    private var held = false
    private var heldStep: AgentTask?

    /// No step begins while the person adds something.
    var isHeld: Bool {
        get { lock.withLock { held } }
        set { lock.withLock { held = newValue } }
    }

    /// Keep `step` until the person has finished adding.
    func waitWhileHeld(_ step: AgentTask) async {
        lock.withLock { heldStep = step }
        while lock.withLock({ held && !isEnded }) { try? await Task.sleep(for: .milliseconds(30)) }
        lock.withLock { heldStep = nil }
    }

    private var added = 0
    /// How often the person added something: work begun before that is not gone on with.
    var additions: Int { lock.withLock { added } }
    static let notAllowed = AgentReply("Not allowed.", isError: true)
    static let addedMeanwhile = AgentReply("Not done: the person has just added something. Go on with that in mind.", isError: true)

    /// What was planned before the person added something is not done.
    func dropPlanned() {
        let left = lock.withLock { () -> [AgentTask] in
            added += 1
            var left = queue.compactMap { if case .step(let task) = $0 { task } else { nil } }
            queue.removeAll { if case .step = $0 { true } else { false } }
            if let heldStep { left.append(heldStep) }
            return left
        }
        for step in left {
            step.stopped = true
            step.end(with: Self.addedMeanwhile)
        }
    }

    func allowTool(_ name: String) { lock.withLock { _ = tools.insert(name) } }
    func allowsTool(_ name: String) -> Bool { lock.withLock { tools.contains(name) } }

    var ended: Bool { lock.withLock { isEnded } }

    /// The step the loop is doing.
    var current: AgentTask? {
        get { lock.withLock { running } }
        set { lock.withLock { (running, actedAtMs) = (newValue, LiveClock.nowMs()) } }
    }

    /// Done so far, for the person.
    var steps: [Step] {
        get { lock.withLock { doneSteps } }
        set { lock.withLock { doneSteps = newValue } }
    }

    /// More steps wait: what they change is told after the last one.
    var hasMore: Bool { lock.withLock { !queue.isEmpty } }

    /// Remember a whole window the model was given.
    /// What the model has seen last. A page opened in the middle of `steps` is read, but nobody tells the model of it.
    var shownLines: [Substring] {
        get { lock.withLock { shown } }
        set { lock.withLock { shown = newValue } }
    }
    func noteShown(_ listing: String) { lock.withLock { shown = listing.split(separator: "\n") } }

    /// What of `listing` is new since the last time: saves the model a look.
    /// After a scroll only what came into view is news, however much that is.
    func news(in listing: String, afterScroll: Bool = false) -> String {
        let whole = listing.split(separator: "\n")
        // Words read off the picture come out a little different each time: no news, unless the window has no others.
        let pictureOnly = listing.contains("shows no controls and no text")
        func told(_ lines: [Substring]) -> [Substring] { pictureOnly ? lines : Array(lines.prefix { !$0.hasPrefix(PICTURE_WORDS) }) }
        let lines = told(whole)
        let before = lock.withLock { () -> [Substring] in
            defer { shown = whole }
            return told(shown)
        }
        let known = Set(before)
        // A row line says nothing by itself.
        let new = lines.filter { !known.contains($0) && $0 != ROW_LINE }
        let isElsewhere = before.first { $0.hasPrefix("Window: ") } != lines.first { $0.hasPrefix("Window: ") }
        // Another window or page: all of it.
        let isOther = isElsewhere || new.count * 2 > lines.count && !afterScroll
        // What went is as much of a result as what came: an archived mail.
        var text = [isElsewhere || afterScroll ? "" : Self.gone(before, now: lines), Self.selected(lines)].filter { !$0.isEmpty }.joined(separator: "\n")
        if !new.isEmpty {
            if !text.isEmpty { text += "\n" }
            text += (isOther ? "The window now:\n" : "New in the window:\n") + (isOther ? lines : new).joined(separator: "\n")
        }
        return Self.cut(text)
    }

    static func cut(_ text: String) -> String { text.count > 4000 ? text.prefix(4000) + "\n[Cut. `look` with `find` has the rest.]" : text }

    /// A line without its id and state: "- [e12] check box “Anna” (on)" and "[e40] Anna" both say Anna.
    private static func said(_ line: Substring) -> String {
        var text = line.hasPrefix("- ") ? line.dropFirst(2) : line
        if text.hasPrefix("["), let end = text.firstIndex(of: "]") { text = text[text.index(after: end)...] }
        if let from = text.firstIndex(of: "\u{201C}"), let to = text.lastIndex(of: "\u{201D}"), from < to { text = text[text.index(after: from)..<to] }
        return text.trimmingCharacters(in: .whitespaces)
    }

    /// The lines that are not there any more, by what they say.
    static func gone(_ before: [Substring], now: [Substring], limit: Int = 25) -> String {
        let left = now.map(said), exact = Set(left)
        var seen = Set<String>()
        let gone = before.map(said).filter { text in
            text.count > 2 && !exact.contains(text) && seen.insert(text).inserted
                // Selected now, or no longer: "selected, Anna" is still Anna.
                && !left.contains { $0.hasSuffix(text) || $0.count > 12 && text.hasSuffix($0) }
        }
        guard !gone.isEmpty else { return "" }
        let more = gone.count > limit ? "\n[and \(gone.count - limit) more]" : ""
        return "Gone from the window (\(gone.count)):\n" + gone.prefix(limit).map { String($0.prefix(120)) }.joined(separator: "\n") + more
    }

    /// How many things of a list are selected: the model must not count.
    static func selected(_ lines: [Substring]) -> String {
        let count = lines.count { $0.contains("] check box ") && $0.hasSuffix(" (on)") }
        return count < 2 ? "" : "[\(count) check boxes are on now.]"
    }

    private var clicks: [String: Int] = [:]
    /// Selecting the same thing of a list again and again: what it was selected
    /// for did not work, and will not the next time.
    func isStuck(on element: Element) -> Bool {
        guard namesListItem(element) else { return false }
        // A state such as "selected" stands before the name, in any language.
        func isSame(_ one: String, _ other: String) -> Bool {
            let end = one.commonSuffix(with: other).count
            return end == min(one.count, other.count) || end >= 12 && end * 10 >= min(one.count, other.count) * 7
        }
        return lock.withLock {
            let name = clicks.keys.first { isSame($0, element.label) } ?? element.label
            clicks[name, default: 0] += 1
            return clicks[name, default: 0] > 3
        }
    }

    /// The place this request only gets to know; nothing may change then.
    var calibrates: AppPlace?
    private var looks = 0, told: Set<String> = []
    /// Counts what a calibration does: it has to come to an end.
    func countLook() -> Int { lock.withLock { looks += 1; return looks } }
    /// The map of a place is given once for each request.
    func isNew(_ place: AppPlace) -> Bool { lock.withLock { told.insert(place.key).inserted } }

    func put(_ next: Next) {
        let (waiter, refused) = lock.withLock { () -> (CheckedContinuation<Next, Never>?, Bool) in
            if isEnded { return (nil, true) }
            defer { self.waiter = nil }
            if self.waiter == nil { queue.append(next) }
            return (self.waiter, false)
        }
        if refused, case .step(let task) = next { task.end(with: Self.over) }
        waiter?.resume(returning: next)
    }

    func next() async -> Next {
        await withCheckedContinuation { continuation in
            let ready = lock.withLock { () -> Next? in
                if isEnded { return .ended }
                if !queue.isEmpty { return queue.removeFirst() }
                waiter = continuation
                return nil
            }
            if let ready { continuation.resume(returning: ready) }
        }
    }

    /// The request is over: nobody waits any longer.
    func end() {
        let (waiter, left) = lock.withLock { () -> (CheckedContinuation<Next, Never>?, [AgentTask]) in
            isEnded = true
            var left = queue.compactMap { if case .step(let task) = $0 { task } else { nil } }
            if let running { left.append(running) }
            queue = []
            running = nil
            defer { self.waiter = nil }
            return (self.waiter, left)
        }
        left.forEach { $0.end(with: Self.over) }
        waiter?.resume(returning: .ended)
    }

    static let over = AgentReply("The person's request is over. Do nothing more.", isError: true)
}

extension RealSession {
    /// Use `brain` for everything the instant rules do not settle.
    /// Think with the model of Pirx on this Mac: nothing is asked elsewhere.
    public func usePirxModel() { dropBrain() }
    /// Load it now. What went wrong; nil when it is ready.
    public func loadPirxModel() async -> String? {
        if withLock({ warmedModel }) != nil { return nil }
        let root = modelsRoot
        return await Task.detached { [weak self] () -> String? in
            do {
                let model = try spawnModel(model: root.appendingPathComponent(PirxCore.LITERT_MODEL_FILENAME), litertLib: nil, dispatchDir: nil)
                _ = try model.ensureReady()
                self?.keepWarm(model)
                return nil
            } catch { return "\(error)" }
        }.value
    }

    public func use(_ brain: any Brain) {
        let server = AgentServer(url: brain.socket) { [weak self] call in
            let guest = brain as? GuestBrain
            await guest?.ready()
            var reply = await self?.answerOwn(call, token: brain.token) ?? ClaudeTurn.over
            if let self, let guest {
                reply = guest.isOver && call.tool != .done ? GuestBrain.over : guest.complete(reply)
                if let turn = runningClaudeTurn, !turn.ended { send(.stepsUpdated(turn.steps + [Step(title: L("Czekam na \(GuestBrain.shownName(call.client))"), status: .current, detail: "brain")])) }
            }
            reply = await self?.withoutSecrets(reply) ?? reply
            if BrainTrace.isOn { BrainTrace.note("  \(reply.isError ? "BŁĄD" : "odpowiedź"): \(reply.text.prefix(260).replacingOccurrences(of: "\n", with: " / "))", since: LiveClock.nowMs()) }
            return reply
        }
        // The old one lets go of the socket first.
        dropBrain()
        // Without it the model hears that its tools do not answer, and says so.
        server.start()
        installBrain(brain, server: server)
        brain.warm()
    }

    /// A document of the person, in the app macOS opens it with.
    private func openFile(_ path: String, turn: ClaudeTurn) async -> AgentReply {
        let file = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).resolvingSymlinksInPath()
        guard FileSearch.isOfThePerson(file.path), FileManager.default.fileExists(atPath: file.path) else { return AgentReply("There is no such file of the person.", isError: true) }
        guard FileSearch.isDocument(file) else { return AgentReply("That is a program or something that can run. The person opens it themselves.", isError: true) }
        guard let handler = NSWorkspace.shared.urlForApplication(toOpen: file), let bundle = Bundle(url: handler), let id = bundle.bundleIdentifier else {
            return AgentReply("No app on this Mac opens that file.", isError: true)
        }
        let name = FileManager.default.displayName(atPath: handler.path).replacingOccurrences(of: ".app", with: "")
        guard !isOffLimitsForAgents(name: name, bundleId: id), liveSettings.blockedApps[id] == nil else { return AgentReply("\(name) is off limits.", isError: true) }
        turn.steps.append(Step(title: L("Otwieram „\(file.lastPathComponent)”"), status: .completed))
        send(.stepsUpdated(turn.steps))
        let additions = turn.additions
        while turn.isHeld, !turn.ended { try? await Task.sleep(for: .milliseconds(30)) }
        guard !turn.ended else { return ClaudeTurn.over }
        guard turn.additions == additions, !brainHasUnread else { return ClaudeTurn.addedMeanwhile }
        turn.isOpening = true
        defer { turn.isOpening = false }
        let how = NSWorkspace.OpenConfiguration()
        how.activates = !opensBehind
        guard let app = try? await NSWorkspace.shared.open([file], withApplicationAt: handler, configuration: how) else { return AgentReply("\(name) could not open it.", isError: true) }
        let title = file.deletingPathExtension().lastPathComponent, started = LiveClock.nowMs()
        while LiveClock.nowMs() - started < 6000, !turn.ended {
            if TargetReader.windowTitle(pid: app.processIdentifier)?.contains(title) == true { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        var look = AgentCall(tool: .look, client: "", session: brainToken)
        look.app = app.localizedName ?? name
        return await answerOwn(look, token: brainToken ?? "", isInternal: turn.followsRecipe)
    }

    /// The person wants to add something: finish the step that runs, begin no
    /// other. False when nothing runs that could take it.
    public func holdSteps() async -> Bool {
        guard let turn = runningClaudeTurn, !turn.ended else { return false }
        turn.isHeld = true
        let started = LiveClock.nowMs()
        while turn.current != nil || turn.isOpening, !turn.ended, LiveClock.nowMs() - started < 4000 { try? await Task.sleep(for: .milliseconds(20)) }
        if turn.ended || turn.current != nil || turn.isOpening {
            turn.isHeld = false
            return false
        }
        return true
    }

    public func releaseSteps() { runningClaudeTurn?.isHeld = false }

    /// Tell the running request something more. False: it is over, so `text`
    /// is a request of its own.
    public func steer(_ text: String) -> Bool {
        guard let turn = runningClaudeTurn, !turn.ended else { return false }
        defer { turn.isHeld = false }
        if turn.addToReplay(text) {
            turn.dropPlanned()
            return true
        }
        guard steerBrain("Użytkownik dopowiada w trakcie pracy: \(text)") else { return false }
        turn.dropPlanned()
        return true
    }

    /// A look, with the words of the picture when the app describes next to
    /// nothing of its window: a drawing, a game, a remote desktop.
    func lookAround(_ call: AgentCall, settings: AgentSettings) async -> AgentReply {
        agentMemories.memory(of: call.session).namesTexts = true
        var reply = await answer(call, settings: settings)
        // Not in the text of the window, but perhaps to be seen in it.
        if !reply.isError, let find = call.find, NOTHING_SAYS.contains(where: reply.text.contains), let place = agentMemories.memory(of: call.session).place,
            let words = await pictureText(pid: place.pid, app: place.app, memory: agentMemories.memory(of: call.session)) {
            let hits = words.split(separator: "\n").dropFirst().filter { says(String($0), find) }
            if !hits.isEmpty { reply.text += "\nBut its picture does (click by id):\n" + hits.joined(separator: "\n") }
        }
        let lines = reply.text.split(separator: "\n")
        let content = lines.drop { !$0.hasPrefix("Content (") }.dropFirst()
        guard !reply.isError, call.find == nil, call.all != true, content.count < 20 else { return reply }
        let memory = agentMemories.memory(of: call.session)
        if let place = memory.place, let words = await pictureText(pid: place.pid, app: place.app, memory: memory, unless: reply.text) { reply.text += "\n" + words }
        return reply
    }

    /// A picture, with its words to click by id: exact where the model would guess a place.
    private func seeAround(_ call: AgentCall, settings: AgentSettings) async -> AgentReply {
        var reply = await answer(call, settings: settings)
        let memory = agentMemories.memory(of: call.session)
        if let picture = reply.picture, let place = memory.place, call.app == nil || call.app == place.app,
            let words = await pictureText(picture, pid: place.pid, app: place.app, memory: memory) { reply.text += "\n" + words }
        return reply
    }

    /// Select words in a field, to format or replace them.
    private func selectText(_ call: AgentCall, turn: ClaudeTurn) -> AgentReply {
        guard let id = call.id, let words = call.text, !words.isEmpty,
            let control = agentMemories.memory(of: call.session).control(id.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")))
        else { return AgentReply("Give the `id` of a field and the `text` to select.", isError: true) }
        if let refusal = directRefusal(control.place, turn: turn) { return refusal }
        guard let ref = control.element.ref, AXActions.select(words, in: ref.element) else {
            return AgentReply("That text could not be selected here. Click into it and use shift with the arrow keys.", isError: true)
        }
        turn.touched = control.element
        noteForRecipe(call, on: control.element, turn: turn)
        return AgentReply("Selected.")
    }

    /// One step of a recipe, by the way it was done the first time.
    func doAgain(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        switch call.tool {
        case .open where call.file != nil: await openFile(call.file ?? "", turn: turn)
        case .open where call.url != nil:
            await openAgain(call, turn: turn, settings: settings)
        case .chooseFile: await chooseFile(call, turn: turn)
        case .wait: await waitForText(call, turn: turn)
        case .click, .type, .press, .scroll, .open: await runStep(call, turn: turn, settings: settings, readsAfter: false)
        case .set: await setValue(call, turn: turn, settings: settings, readsAfter: false)
        case .select: selectText(call, turn: turn)
        case .script: await runScript(call, turn: turn, settings: settings)
        default: AgentReply("No step.", isError: true)
        }
    }

    /// A page of a known way, with its window awake as in any other work.
    private func openAgain(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        let reply = await runStep(call, turn: turn, settings: settings, readsAfter: false)
        if !reply.isError, let url = call.url, let place = agentMemories.memory(of: call.session).place {
            _ = await workIn(page: url, pid: place.pid)
            // The person's app is over it again only by now.
            await stayAwake()
            followWindow(pid: place.pid)
        }
        return reply
    }

    /// Why a value may not be set or a text selected directly, without the live
    /// loop and its checks; nil when it may.
    private func directRefusal(_ place: AgentMemory.Place, turn: ClaudeTurn) -> AgentReply? {
        guard !turn.ended else { return ClaudeTurn.over }
        guard !turn.isHeld else { return ClaudeTurn.addedMeanwhile }
        guard !isSystemPromptShowing() else {
            return AgentReply("macOS asks the person for a password or a permission. Tell them to answer it.", isError: true)
        }
        guard screenProbeOverride == nil else { return nil }
        guard liveFrontApp()?.pid == place.pid else { return AgentReply("\(place.app) is not in front. Use `open` first.", isError: true) }
        let bundleId = bundleIdentifier(pid: place.pid) ?? ""
        guard liveSettings.blockedApps[bundleId] == nil, !isOffLimitsForAgents(name: place.app, bundleId: bundleId) else {
            return AgentReply("\(place.app) is off limits.", isError: true)
        }
        if isSystemSettings(name: place.app, bundleId: bundleId), settingsPane(pid: place.pid) != .free {
            return AgentReply("In this pane use `click` or the keys, which ask the person.", isError: true)
        }
        guard guest?.worksAlone == true || liveSettings.policy == .always || liveSettings.allowedApps[bundleId] != nil else {
            return AgentReply("The person has not allowed \(place.app) for good. Use `click`, `drag` or the keys, which ask.", isError: true)
        }
        return nil
    }

    private func showMark(_ call: AgentCall) -> AgentReply {
        let note = String((call.note ?? "").prefix(120))
        let memory = agentMemories.memory(of: call.session)
        let frame: CGRect
        var ref: AXRef?
        if let id = call.id?.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")), !id.isEmpty {
            guard let element = memory.control(id)?.element else { return AgentReply("There is no control \(id.prefix(20)). Call `look`.", isError: true) }
            guard element.menu == nil else {
                return AgentReply("\(element.shownName) is in a closed menu. Mark the menu's name in the menu bar, and say the rest in words.", isError: true)
            }
            guard element.width > 0, element.height > 0 else { return AgentReply("That control does not show. Scroll to it first.", isError: true) }
            frame = CGRect(x: element.x, y: element.y, width: element.width, height: element.height)
            ref = element.ref
        } else {
            guard let pid = memory.place?.pid, let point = place(of: call, pid: pid) else {
                return AgentReply("Give an `id`, or `x` and `y` from 0 to 1.", isError: true)
            }
            frame = CGRect(x: point.x - 22, y: point.y - 22, width: 44, height: 44)
        }
        markShown?(frame, note, ref)
        return AgentReply("Marked.")
    }

    /// One tool call of our own Claude.
    /// `isInternal`: Pirx reads a window for itself while it follows a known way. What comes from outside never does.
    func answerOwn(_ call: AgentCall, token: String, isInternal: Bool = false) async -> AgentReply {
        let turn = runningClaudeTurn, reply = await answerStep(call, token: token, isInternal: isInternal)
        // What the model was told, for the person to see afterwards. A known way tells nobody anything.
        if let turn, !turn.followsRecipe, !reply.isError || reply.picture != nil {
            switch call.tool {
            case .files: turn.sent.add(L("nazwy plików"))
            case .mail: turn.sent.add(L("skrzynka Pirxa"))
            case .accounts: turn.sent.add(L("nazwy kont"))
            case .look, .screenshot, .open, .steps, .click, .type, .press, .scroll, .set, .select, .drag, .script, .saved:
                if let app = agentMemories.memory(of: call.session).place?.app { turn.sent.add(app) }
            default: break
            }
            if reply.picture != nil { turn.sent.pictures += 1 }
        }
        return reply
    }

    private func answerStep(_ call: AgentCall, token: String, isInternal: Bool) async -> AgentReply {
        guard liveScreenIsReal, call.session == token, [.click, .type, .press, .scroll, .drag, .open, .set, .select, .steps, .chooseFile, .saved, .signIn, .newAccount, .confirm, .done].contains(call.tool), let pid = appToTake(for: call) else {
            return await answerInTurn(call, token: token, isInternal: isInternal)
        }
        guard await takeApp(pid) else { return AgentReply(Self.appIsBusy, isError: true) }
        defer { sharedApp.leave() }
        return await answerInTurn(call, token: token, isInternal: isInternal)
    }

    private func answerInTurn(_ call: AgentCall, token: String, isInternal: Bool) async -> AgentReply {
        guard call.session == token else { return ClaudeTurn.notAllowed }
        let settings = AgentSettings(
            isOn: true, access: .act, asksForEachApp: false, takesPictures: true
        )
        if call.tool == .connect { return await answer(call, settings: settings) }
        if guest?.looksOnly == true, ![.look, .screenshot, .files, .wait, .done].contains(call.tool) {
            return AgentReply("The person lets agents read the screen and nothing more. They can change that in Pirx: Add-ons (Dodatki) › Claude Code and Codex.", isError: true)
        }
        // A late call of the request before must not become a step of this one.
        guard let turn = runningClaudeTurn, brainIsAsking && !turn.followsRecipe || isInternal && turn.followsRecipe else { return ClaudeTurn.over }
        if turn.onlyPlans, !PlanFirst.allowed.contains(call.tool) { return AgentReply(PlanFirst.refusal, isError: true) }
        if turn.calibrates != nil, let refusal = calibrationRefusal(call, turn: turn) { return refusal }
        turn.beginCall()
        defer { turn.endCall() }
        if guest == nil, call.tool != .consent, !turn.followsRecipe {
            if turn.isEnough {
                // A model that does not hear it goes on at the person's cost.
                if turn.countRefusal() > 3 { cancelCurrentRequest() }
                return ClaudeTurn.enough
            }
            // Nobody is there to answer for a request at a set time: it gets more, and then it ends.
            if withLock({ request?.isUnattended ?? false }) {
                if turn.countStep(limit: stepLimit * 3) != nil {
                    turn.isEnough = true
                    return ClaudeTurn.enoughAlone
                }
            } else if let count = turn.countStep(limit: stepLimit), let askConsent {
                let input = (try? JSONSerialization.data(withJSONObject: ["kroki": "\(count)"])).map { String(decoding: $0, as: UTF8.self) } ?? ""
                let asked = LiveClock.nowMs(), goesOn = await askConsent(ToolUse(name: "mcp__pirx__dalej", input: input)) != .showOnly
                BrainTrace.note("  pytanie po \(count) krokach: \(goesOn ? "dalej" : "dość")", since: asked)
                if goesOn { turn.grantMore() } else { turn.isEnough = true }
                if turn.ended { return ClaudeTurn.over }
                if turn.isEnough { return ClaudeTurn.enough }
            }
        }
        if call.tool == .open, call.url == nil, call.file == nil {
            workWindow = nil
            withLock { closedIn = nil }
        }
        // Another app can be meant, and then nothing here is about the one before.
        if let place = agentMemories.memory(of: call.session).place, ![.open, .files, .wait, .done, .handOver, .accounts, .mail, .script, .saved].contains(call.tool),
            call.app.map({ AppIndex.shared.resolve($0).singleApp?.bundleId == NSRunningApplication(processIdentifier: place.pid)?.bundleIdentifier }) ?? true,
            case .tab(let title)? = followWindow(pid: place.pid) {
            return AgentReply("Not done: " + Theirs.tab(title).refusal + ".", isError: true)
        }
        await stayAwake()
        let began = LiveClock.nowMs()
        defer { BrainTrace.note("\(call.tool.rawValue) \(call.id ?? call.app ?? call.keys ?? "")", since: began) }
        switch call.tool {
        case .screenshot where call.app == nil && turn.fragment != nil:
            var reply = AgentReply("The part of the screen the person marked. Places in it cannot be clicked.")
            (reply.picture, turn.fragment) = (turn.fragment, nil)
            return reply
        case .open where call.file != nil:
            let reply = await openFile(call.file ?? "", turn: turn)
            if !reply.isError { noteForRecipe(call, on: nil, turn: turn) }
            return reply
        case .files:
            return await FileSearch.reply(for: call.name ?? "")
        case .saved:
            if brainHasUnread { return ClaudeTurn.addedMeanwhile }
            return await doSaved(call, turn: turn, settings: settings)
        case .watch:
            return await watch(call, turn: turn)
        case .open where call.url?.hasPrefix(Self.settingsScheme) == true:
            return await openPane(call, token: call.session ?? "", settings: settings)
        case .wait:
            let reply = await waitForText(call, turn: turn)
            if !reply.isError { noteForRecipe(call, on: nil, turn: turn) }
            return reply
        case .handOver:
            return await handOver(call)
        case .chooseFile:
            var reply = await chooseFile(call, turn: turn)
            guard !reply.isError else { return reply }
            noteForRecipe(call, on: nil, turn: turn, reply: reply)
            let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
            if !window.isError { reply.text += "\n" + turn.news(in: window.text) }
            return reply
        case .begin:
            return ClaudeTurn.over
        case .accounts:
            return listAccounts()
        // What these do is another thing each time.
        case .signIn:
            turn.stopRecording()
            return await signIn(call)
        case .newAccount:
            turn.stopRecording()
            return await newAccount(call)
        case .confirm:
            turn.stopRecording()
            return await confirm(call)
        case .mail:
            return await readMail(call)
        case .done:
            if let count = turn.endsUnread(), guest != nil, call.text?.isEmpty == false {
                return AgentReply("Not finished yet: this took \(count) steps, and nothing was read since the last one. `look` (best with `find`) whether all of it is as the person asked. Then, or if you have checked it another way, call `done` again.", isError: true)
            }
            if takesNotes, let learned = call.note, guest != nil, let app = agentMemories.memory(of: call.session).place.flatMap({ NSRunningApplication(processIdentifier: $0.pid) }),
                let bundleId = app.bundleIdentifier, let name = app.localizedName, AppHints.mayLearn(from: bundleId) { AppHints.shared.add(learned, app: name, bundleId: bundleId) }
            if let name = call.name, !name.isEmpty, guest != nil, let problem = await makeRequest(call, called: name, turn: turn) { return AgentReply(problem, isError: true) }
            // An interrupted call ends the copy as well, but not the work: then everything stays.
            if guest != nil, call.keepOpen != true { await closeOwnWindow() }
            guest?.finish(call.text ?? "")
            return AgentReply("Done.")
        case .look, .screenshot:
            var reply = call.tool == .look ? await lookAround(call, settings: settings) : await seeAround(call, settings: settings)
            // What was read is the window of the work from now on, before the person can turn to another one.
            if !reply.isError, let place = agentMemories.memory(of: call.session).place { followWindow(pid: place.pid) }
            if call.tool == .look, call.find == nil, !reply.isError { turn.noteShown(reply.text) }
            if !reply.isError { turn.noteActed(false) }
            // Asked to work behind the front app: what it reads is where it works, and there is nothing to open.
            if turn.staysBehind, !reply.isError, liveScreenIsReal, let place = agentMemories.memory(of: call.session).place, call.app != nil {
                turn.behind = isInFront(place.pid) ? nil : .init(pid: place.pid, name: place.app)
                reply.text = reply.text.replacingOccurrences(of: "Not in front: `open` \(place.app) before you work in it.", with: "You work in \(place.app) now, behind the app the person is in.")
            }
            return reply
        case .stop, .connect, .wait:
            return AgentReply("")
        case .show:
            return showMark(call)
        case .select:
            return selectText(call, turn: turn)
        case .script:
            if brainHasUnread { return ClaudeTurn.addedMeanwhile }
            return await runScript(call, turn: turn, settings: settings)
        case .consent:
            return await consent(to: ToolUse(name: call.toolName ?? "", input: call.input ?? "{}"), turn: turn)
        case .scroll where call.text?.isEmpty == false && !turn.followsRecipe:
            return await scroll(call, until: call.text ?? "", turn: turn, settings: settings)
        case .click, .type, .press, .scroll, .drag, .open:
            // Opening something behind is no click and no key: it neither answers the prompt nor takes the keyboard from it.
            guard call.tool == .open && opensBehind || !isSystemPromptShowing() else {
                return AgentReply("macOS asks the person for a password or a permission. Tell them to answer it.", isError: true)
            }
            // Asked for before the model has read what the person added.
            if brainHasUnread { return ClaudeTurn.addedMeanwhile }
            // Of several steps asked for at once, those after a failed one would
            // go wherever things are now. No model answers this fast by itself.
            guard LiveClock.nowMs() - turn.failedAtMs > 250 else {
                turn.failedAtMs = LiveClock.nowMs()
                return AgentReply("Not done: the step before it failed.", isError: true)
            }
            var call = call
            if call.tool == .open, call.url != nil {
                let additions = turn.additions
                sharedApp.pause()
                await SitePace.shared.wait(for: call.url)
                await goOnInApp()
                guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
                // The next page belongs where the work is, not in whatever browser macOS opens links with.
                if call.app == nil, withLock({ openedWindow }) != nil, let place = agentMemories.memory(of: call.session).place, PirxCore.isBrowserApp(place.app) { call.app = place.app }
            }
            let reply = await runStep(call, turn: turn, settings: settings)
            if call.tool == .press, call.keys?.lowercased() == "cmd+w", !reply.isError, let place = agentMemories.memory(of: call.session).place, case .tab? = followWindow(pid: place.pid) {
                return AgentReply("Done: the tab is closed. What \(place.app) shows now is the person's: `open` an address to go on there.")
            }
            if call.tool == .open, let url = call.url, !reply.isError, let place = agentMemories.memory(of: call.session).place, await workIn(page: url, pid: place.pid) {
                let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
                // The browser may have named the tab from before until now.
                followWindow(pid: place.pid)
                // The step has noted it as shown already, so what is new says nothing.
                let news = window.isError ? "`look` to read it." : ClaudeTurn.cut(window.text)
                return AgentReply("Done: the page is open in a window of your own.\n" + news + AppHints.shared.words(for: nil, site: URL(string: url)?.host()?.lowercased()))
            }
            return reply
        case .set:
            if brainHasUnread { return ClaudeTurn.addedMeanwhile }
            return await setValue(call, turn: turn, settings: settings, readsAfter: true)
        case .steps:
            if brainHasUnread { return ClaudeTurn.addedMeanwhile }
            return await runSteps(call, turn: turn, settings: settings)
        }
    }

    /// Down a list that loads more as one goes, until it says `text`. No model reads what passes by.
    private func scroll(_ call: AgentCall, until text: String, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        if brainHasUnread { return ClaudeTurn.addedMeanwhile }
        guard !isSystemPromptShowing() else { return AgentReply("macOS asks the person for a password or a permission. Tell them to answer it.", isError: true) }
        let began = LiveClock.nowMs(), additions = turn.additions
        var step = call, look = AgentCall(tool: .look, client: "", session: call.session), last = "", still = 0, rounds = 0
        (step.text, step.amount) = (nil, call.amount ?? 3)
        turn.stopRecording()
        while !turn.ended, !Task.isCancelled, turn.additions == additions {
            look.find = nil
            let window = await lookAround(look, settings: settings)
            guard !window.isError else { return window }
            look.find = text
            let found = await lookAround(look, settings: settings)
            if !found.isError, !NOTHING_SAYS.contains(where: found.text.contains) { return AgentReply("Scrolled \(rounds) times.\n" + found.text) }
            // The end of a list that loads more shows nothing new for a moment.
            still = window.text == last ? still + 1 : 0
            last = window.text
            guard still < 3 else { return AgentReply("That is the end: it scrolls no further, and nothing on the way said \u{201C}\(text.prefix(100))\u{201D}.", isError: true) }
            guard LiveClock.nowMs() - began < 40_000 else { return AgentReply("After \(rounds) times of scrolling nothing has said \u{201C}\(text.prefix(100))\u{201D} yet, and the list goes on. Call it again to go on from here, or look for a search field.", isError: true) }
            let reply = await runStep(step, turn: turn, settings: settings, readsAfter: false)
            if reply.isError { return reply }
            rounds += 1
            try? await Task.sleep(for: .milliseconds(still > 0 ? 500 : 120))
        }
        return turn.ended ? ClaudeTurn.over : ClaudeTurn.addedMeanwhile
    }

    /// Several steps in one call: only the last one is waited out and looked at.
    private func runSteps(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        let reply = await doSteps(call, turn: turn, settings: settings)
        // However it ended: the window of the person has its focus back.
        await returnFocus()
        return reply
    }

    private func doSteps(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        guard let steps = call.steps, !steps.isEmpty else { return AgentReply("Give `steps`.", isError: true) }
        var told: [String] = []
        let additions = turn.additions
        for (index, step) in steps.enumerated() {
            guard !Task.isCancelled else { return ClaudeTurn.over }
            guard turn.additions == additions else {
                return AgentReply("\(index) of \(steps.count) steps done. \(ClaudeTurn.addedMeanwhile.text)", isError: true)
            }
            let isLast = index == steps.count - 1
            turn.isInBatch = !isLast
            defer { turn.isInBatch = false }
            var reply: AgentReply, step = step
            let stepBegan = LiveClock.nowMs()
            if step.id == nil, let name = step.name, !name.isEmpty {
                switch await named(name, session: call.session, turn: turn) {
                case .success(let id): step.id = id
                case .failure(let problem): (step.tool, step.text) = (.stop, problem.text)
                }
            }
            // "e7" and "7" in one step, and e7 is the 8: nobody can tell which is meant, and the wrong one would be done.
            if let id = step.id, let name = step.name, !name.isEmpty, let mixUp = mixUp(id, name, session: call.session) { (step.tool, step.text) = (.stop, mixUp) }
            // Finding it can take a moment, in which the person may have added something.
            if turn.additions != additions { (step.tool, step.text) = (.stop, ClaudeTurn.addedMeanwhile.text) }
            switch step.tool {
            case .stop where step.text != nil: reply = AgentReply(step.text ?? "", isError: true)
            case .click, .type, .press: reply = await runStep(step, turn: turn, settings: settings, readsAfter: isLast)
            case .set: reply = await setValue(step, turn: turn, settings: settings, readsAfter: isLast)
            case .select: reply = selectText(step, turn: turn)
            case .chooseFile:
                step.session = call.session
                reply = await chooseFile(step, turn: turn)
                if !reply.isError { noteForRecipe(step, on: nil, turn: turn, reply: reply) }
            // One page after another, such as the same change on each of ten.
            case .open where step.url != nil:
                step.session = call.session
                let seen = turn.shownLines
                reply = await answerStep(step, token: call.session ?? "", isInternal: turn.followsRecipe)
                if !isLast { turn.shownLines = seen }
            case .wait:
                await returnFocus()
                reply = await waitForText(step, turn: turn)
                if !reply.isError { noteForRecipe(step, on: nil, turn: turn) }
            default: reply = AgentReply("Unknown step.", isError: true)
            }
            BrainTrace.note("  krok \(index + 1) \(step.tool.rawValue)", since: stepBegan)
            guard !reply.isError else {
                BrainTrace.note("PRZERWANE na kroku \(index + 1) z \(steps.count): \(reply.text.prefix(200))", since: LiveClock.nowMs())
                reply.text = "Step \(index + 1) of \(steps.count) was not done, nor those after it: \(reply.text)"
                let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
                if !window.isError { reply.text += "\n" + turn.news(in: window.text) }
                return reply
            }
            if isLast { told.append(reply.text) }
        }
        // Seen as one piece of work, and what came of it is told below.
        turn.countAsOne(of: steps.count)
        // What was waited for is what the next step is about: told now, it saves the model a look.
        if let last = steps.last?.tool, [.wait, .chooseFile].contains(last), !turn.ended {
            let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
            if !window.isError { told.append(turn.news(in: window.text)) }
        }
        return AgentReply("All \(steps.count) steps done.\n" + told.joined(separator: "\n"))
    }

    /// Until the window says something, or no longer does. No model waits meanwhile.
    private func waitForText(_ step: AgentCall, turn: ClaudeTurn) async -> AgentReply {
        sharedApp.pause()
        let reply = await untilText(step, turn: turn)
        await goOnInApp()
        return reply
    }

    private func untilText(_ step: AgentCall, turn: ClaudeTurn) async -> AgentReply {
        guard let text = step.text, !text.isEmpty, let place = agentMemories.memory(of: step.session).place else {
            return AgentReply("Give the `text` to wait for.", isError: true)
        }
        let seconds = Double(min(max(step.amount ?? 20, 1), 50))
        let wantsGone = step.value == "gone", began = LiveClock.nowMs(), additions = turn.additions
        var first: String?, last = "", changedAt = began
        while !turn.ended, !Task.isCancelled, turn.additions == additions {
            let target = TargetInfo(appName: place.app, pid: place.pid)
            if let screen = await readWindow(target) {
                let listing = agentListing(app: place.app, window: nil, reading: screen.reading, find: nil, isLoading: false, notes: [], menuCommands: [], frame: nil, id: { _ in "" }, isWhole: true)
                let isThere = plainBlanks(listing).range(of: plainBlanks(text), options: [.caseInsensitive, .diacriticInsensitive]) != nil
                if isThere != wantsGone {
                    turn.noteActed(false)
                    return AgentReply("It is \(wantsGone ? "gone" : "there").")
                }
                if first == nil { first = listing }
                if listing != last { (last, changedAt) = (listing, LiveClock.nowMs()) }
                // Something else came instead, and nothing more happens.
                if step.amount == nil, !wantsGone, listing != first, !screen.isLoading, LiveClock.nowMs() - changedAt > 2500 {
                    if await pictureSays(text, in: place) { return AgentReply(Self.onlyInThePicture) }
                    return AgentReply("The window has changed and is quiet now, but it does not say \u{201C}\(text)\u{201D}.", isError: true)
                }
            }
            guard LiveClock.nowMs() - began < seconds * 1000 else {
                if !wantsGone, await pictureSays(text, in: place) { return AgentReply(Self.onlyInThePicture) }
                return AgentReply("After \(Int(seconds)) seconds the window still \(wantsGone ? "says" : "does not say") \u{201C}\(text)\u{201D}.", isError: true)
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return turn.ended ? ClaudeTurn.over : ClaudeTurn.addedMeanwhile
    }

    static let onlyInThePicture = "It is there, but only in the picture of the window, such as behind a dialog: `screenshot` gives its words with ids."

    /// A page hides what lies under its dialog from every reader of the screen, not from the eye.
    private func pictureSays(_ text: String, in place: AgentMemory.Place) async -> Bool {
        guard let words = await pictureText(pid: place.pid, app: place.app, memory: AgentMemory()) else { return false }
        return plainBlanks(words).range(of: plainBlanks(text), options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    /// What is wrong when a step names one control and gives the id of another that is there too.
    private func mixUp(_ id: String, _ name: String, session: String?) -> String? {
        let memory = agentMemories.memory(of: session), id = id.trimmingCharacters(in: CharacterSet(charactersIn: "[] "))
        func same(_ label: String) -> Bool { plainBlanks(label).caseInsensitiveCompare(plainBlanks(name)) == .orderedSame }
        guard let meant = memory.control(id)?.element, !same(meant.label), let other = memory.shownIds(where: { same($0.label) }).first else { return nil }
        return "\(id) is \u{201C}\(meant.label.prefix(60))\u{201D}, and \u{201C}\(name.prefix(60))\u{201D} is \(other). Say again which one you mean."
    }

    /// The one control with that name, once it shows. All the checks of a step
    /// come after this: it only finds what is meant.
    private func named(_ name: String, session: String?, turn: ClaudeTurn) async -> Result<String, Refusal> {
        let memory = agentMemories.memory(of: session), started = LiveClock.nowMs()
        guard let place = memory.place else { return .failure(Refusal("Look at the window first.")) }
        var count = 0
        repeat {
            let tree = (try? PirxCore.liveTree(frontPid: place.pid))?.elements ?? []
            func isIt(_ element: Element) -> Bool {
                element.enabled && element.menu == nil && element.role != "AXHeading" && plainBlanks(element.label).caseInsensitiveCompare(plainBlanks(name)) == .orderedSame
            }
            var found = tree.filter(isIt)
            if found.isEmpty, liveScreenIsReal { found = listedControls(pid: place.pid, elements: tree).filter(isIt) }
            // "Close" of the page, not the one on the tab of the browser.
            if found.count > 1, PirxCore.isBrowserApp(place.app), case let inPage = found.filter({ isInWebArea($0) }), !inPage.isEmpty { found = inPage }
            count = found.count
            if count == 1 { return .success(memory.id(of: found[0], in: place)) }
            try? await Task.sleep(for: .milliseconds(60))
        } while LiveClock.nowMs() - started < 1200 && !turn.ended
        if count == 0, liveScreenIsReal, !turn.ended {
            // An option of a list a page has drawn is often a plain text.
            _ = await lookAround(AgentCall(tool: .look, client: "", session: session), settings: AgentSettings(isOn: true))
            let texts = memory.shownIds { plainBlanks($0.label).caseInsensitiveCompare(plainBlanks(name)) == .orderedSame }
            if texts.count == 1 { return .success(texts[0]) }
        }
        return .failure(Refusal(count == 0 ? "Nothing here is called \u{201C}\(name)\u{201D}." : "\(count) controls are called \u{201C}\(name)\u{201D}: use an id."))
    }

    /// A slider by its value; everything else by the steps a person would take.
    private func setValue(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings, readsAfter: Bool) async -> AgentReply {
        // Kept as one step, whatever clicks it takes: `set` does nothing to what is set already.
        let element = call.id.flatMap { agentMemories.memory(of: call.session).control($0.trimmingCharacters(in: CharacterSet(charactersIn: "[] "))) }?.element
        let isRecording = turn.isRecording
        turn.holdsRecording = true
        let reply = await giveValue(call, turn: turn, settings: settings, readsAfter: readsAfter)
        turn.holdsRecording = false
        if isRecording, !reply.isError { noteForRecipe(call, on: element, turn: turn) }
        return reply
    }

    private func giveValue(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings, readsAfter: Bool) async -> AgentReply {
        let memory = agentMemories.memory(of: call.session)
        guard let id = call.id?.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")), let value = call.value,
            let control = memory.control(id)
        else { return AgentReply("Give the `id` of a control and its new `value`.", isError: true) }
        let element = control.element
        var step = call
        switch element.role {
        case "AXCheckBox", "AXSwitch", "AXRadioButton":
            let wanted = ["on", "true", "1", "tak", "wł", "włączone"].contains(value.lowercased())
            if element.on == wanted { return AgentReply("It is \(value) already.") }
            step.tool = .click
            return await runStep(step, turn: turn, settings: settings, readsAfter: readsAfter)
        // A list a page has drawn itself: nothing can be typed into it.
        case "AXComboBox" where !AXActions.isTextField(element):
            return await chooseInPage(value, from: call, turn: turn, settings: settings, readsAfter: readsAfter)
        case _ where fieldRoles.contains(element.role):
            // Under a film on the whole screen no keys can come here, but the page still takes a value.
            if case .fullScreen? = followWindow(pid: control.place.pid), directRefusal(control.place, turn: turn) == nil, !holdsCardNumber(value), !PirxCore.isDeniedTypedText(value),
                let isSeen = AXActions.setWhole(value, in: element) {
                var reply = await valueIsSet(element, to: value, place: control.place, call: call, turn: turn, settings: settings, readsAfter: readsAfter)
                if !isSeen { reply.text += "\nThe page took it, but it is hidden behind what the person has on the whole screen and does not show it yet: check it after saving." }
                return reply
            }
            (step.tool, step.text, step.at) = (.type, value, "all")
            return await runStep(step, turn: turn, settings: settings, readsAfter: readsAfter)
        case "AXPopUpButton", "AXMenuButton", "AXComboBox":
            return await choose(value, from: call, turn: turn, settings: settings, readsAfter: readsAfter)
        case "AXDateField", "AXTimeField", "AXDateTimeArea":
            guard let ref = element.ref else { return AgentReply("Look again.", isError: true) }
            guard let date = DateParts(value) else { return AgentReply("Give the date or the time as \(DateParts.formats).", isError: true) }
            if let refusal = directRefusal(control.place, turn: turn) { return refusal }
            let field = element.role == "AXDateTimeArea" ? ref : await describedField(element, ref, pid: control.place.pid, turn: turn)
            let problem = await setDate(date, in: field.element, place: control.place, turn: turn)
            if !turn.isInBatch { await returnFocus() }
            if let problem { return AgentReply(problem, isError: true) }
            return await valueIsSet(element, to: value, place: control.place, call: call, turn: turn, settings: settings, readsAfter: readsAfter)
        default:
            guard let number = Double(value.replacingOccurrences(of: ",", with: ".")), let ref = element.ref else {
                return AgentReply("This control takes a number.", isError: true)
            }
            if let refusal = directRefusal(control.place, turn: turn) { return refusal }
            guard !needsConfirmation(task: "", label: element.label), AXActions.set(number, in: ref.element) else {
                return AgentReply("Its value cannot be set. Use `drag` or the arrow keys.", isError: true)
            }
            return await valueIsSet(element, to: value, place: control.place, call: call, turn: turn, settings: settings, readsAfter: readsAfter)
        }
    }

    private func valueIsSet(_ element: Element, to value: String, place: AgentMemory.Place, call: AgentCall, turn: ClaudeTurn, settings: AgentSettings, readsAfter: Bool) async -> AgentReply {
        turn.steps.append(Step(title: L("Ustaw „\(element.label)” na \(value)"), status: .completed))
        send(.stepsUpdated(turn.steps))
        actionLog.record(ActionLogEntry(request: withLoggedText(), action: "set", target: "\(element.label): \(value)", app: place.app, result: "done"))
        var reply = AgentReply("Set to \(value).")
        guard readsAfter else { return reply }
        try? await Task.sleep(for: .milliseconds(80))
        let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
        if !window.isError { reply.text += "\n" + turn.news(in: window.text) }
        return reply
    }

    /// A browser describes its page anew after a list was open, and for a moment a date field has no parts, or is another element.
    private func describedField(_ field: Element, _ ref: AXRef, pid: Int32, turn: ClaudeTurn) async -> AXRef {
        for _ in 0..<12 where !turn.ended {
            if !AXActions.dateParts(ref.element).isEmpty { return ref }
            let same = ((try? PirxCore.liveTree(frontPid: pid))?.elements ?? []).filter { $0.role == field.role && $0.label == field.label }
            if same.count == 1, let new = same[0].ref, !AXActions.dateParts(new.element).isEmpty { return new }
            try? await Task.sleep(for: .milliseconds(80))
        }
        return ref
    }

    /// Each part gets the focus and its digits, as by hand. nil: all of it stands there; otherwise what went wrong.
    private func setDate(_ date: DateParts, in field: AXUIElement, place: AgentMemory.Place, turn: ClaudeTurn) async -> String? {
        if let isSet = AXActions.setDate(date, in: field) { return isSet ? nil : "The control did not take that date." }
        let parts = AXActions.dateParts(field), twelve = parts.contains { $0.part == .halfOfDay }
        guard !parts.isEmpty else { return "This field shows no parts for a date: click it and type the digits with `press`." }
        let missing = parts.filter { ![.second, .halfOfDay].contains($0.part) && date.number(for: $0.part) == nil }
        guard missing.isEmpty else { return "This field wants more than that. Give it as \(DateParts.formats)." }
        for (part, element) in parts {
            guard !turn.ended, !turn.isHeld, directRefusal(place, turn: turn) == nil else { return "Stopped before all of it was typed: look again." }
            // The digits go to the window with the focus: another one of this browser gives it up for a moment.
            if followWindow(pid: place.pid) != nil, await !borrowFocus(pid: place.pid) { return "Stopped before all of it was typed: look again." }
            guard AXActions.focusPart(element) else { return "The field did not take the cursor." }
            try? await Task.sleep(for: .milliseconds(40))
            if part == .halfOfDay {
                // The first letter differs from language to language; up and down do not. 1 is the morning, 2 the afternoon.
                AXActions.set(date.isAfternoon ? 2 : 1, in: element)
                continue
            }
            guard let number = date.number(for: part, twelve: twelve) else { continue }
            // Such a part takes keys, not text.
            for digit in String(format: part == .year ? "%04d" : "%02d", number) { pressIn(place.pid, KeyCombo(modifiers: [], key: String(digit))) }
            for _ in 0..<20 where AXActions.number(in: element) != number { try? await Task.sleep(for: .milliseconds(30)) }
            guard AXActions.number(in: element) == number else { return "The field did not take \(number): look at what it says now." }
        }
        return nil
    }

    /// Open a list and click one of its options, both with all the checks of a click.
    private func choose(_ option: String, from call: AgentCall, turn: ClaudeTurn, settings: AgentSettings, readsAfter: Bool) async -> AgentReply {
        if let quiet = await chooseWithKeys(option, from: call, turn: turn, readsAfter: readsAfter, settings: settings) { return quiet }
        let known = agentMemories.memory(of: call.session)
        // What said so before the list was opened is none of its options.
        let before = Set(known.shownIds { plainBlanks($0.label).caseInsensitiveCompare(plainBlanks(option)) == .orderedSame })
        var open = call
        open.tool = .click
        let wasInBatch = turn.isInBatch
        turn.isInBatch = true
        let opened = await runStep(open, turn: turn, settings: settings, readsAfter: false)
        turn.isInBatch = wasInBatch
        guard !opened.isError, let place = agentMemories.memory(of: call.session).place else {
            if !wasInBatch { await returnFocus() }
            return opened
        }
        let memory = agentMemories.memory(of: call.session), started = LiveClock.nowMs(), additions = turn.additions
        let list = call.id.flatMap { memory.control($0.trimmingCharacters(in: CharacterSet(charactersIn: "[] "))) }?.element
        var options: [Element] = []
        while LiveClock.nowMs() - started < 1200, !turn.ended {
            let tree = (try? PirxCore.liveTree(frontPid: place.pid))?.elements ?? []
            options = tree.filter { $0.role == "AXMenuItem" || $0.role == "AXMenuItemCheckbox" }
            if let found = options.first(where: { $0.label.caseInsensitiveCompare(option) == .orderedSame }) {
                // Only of the list that has it: a page can have menus of its own at the same time.
                if options.count > 1, let list, isInWebArea(list) {
                    let key = listKey(list, pid: place.pid)
                    withLock { listOptions[key] = options.map(\.label) }
                }
                var pick = call
                (pick.tool, pick.id) = (.click, memory.id(of: found, in: place))
                let list = call.id.flatMap { memory.control($0.trimmingCharacters(in: CharacterSet(charactersIn: "[] "))) }?.element.ref
                let reply = await runStep(pick, turn: turn, settings: settings, readsAfter: readsAfter)
                guard !reply.isError, let list else { return reply }
                // The list closes on its own time, and the next step must not overtake it.
                let picked = LiveClock.nowMs()
                var shows: Bool?
                while LiveClock.nowMs() - picked < 900, !turn.ended {
                    shows = AXActions.shows(option, in: list.element)
                    if shows == true { return reply }
                    try? await Task.sleep(for: .milliseconds(25))
                }
                // A list that never says what is chosen: the click has to do.
                if shows == nil { return reply }
                if await chooseByTyping(option, from: call, list: list, turn: turn, settings: settings) {
                    guard readsAfter else { return AgentReply("Chosen: \(option).") }
                    let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
                    return AgentReply("Chosen: \(option).\n" + (window.isError ? "" : turn.news(in: window.text)))
                }
                return AgentReply("The list does not show \u{201C}\(option)\u{201D} after choosing it. Look again.", isError: true)
            }
            try? await Task.sleep(for: .milliseconds(40))
        }
        // A button of a page that opens a list of plain texts.
        if let list, isInWebArea(list), liveScreenIsReal, !turn.ended, case let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings), !window.isError {
            guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
            let found = memory.shownIds { $0.label != list.label && plainBlanks($0.label).caseInsensitiveCompare(plainBlanks(option)) == .orderedSame }.filter { !before.contains($0) }
            if found.count == 1 {
                var pick = call
                (pick.tool, pick.id, pick.value) = (.click, found[0], nil)
                return await runStep(pick, turn: turn, settings: settings, readsAfter: readsAfter)
            }
        }
        var close = call
        (close.tool, close.keys) = (.press, "escape")
        _ = await runStep(close, turn: turn, settings: settings, readsAfter: false)
        let names = options.prefix(40).map(\.label).joined(separator: ", ")
        return AgentReply("There is no option \u{201C}\(option)\u{201D}." + (names.isEmpty ? " The list did not open." : " There are: \(names)."), isError: true)
    }

    /// Open a list that is a part of the page, and click the option that shows then.
    private func chooseInPage(_ option: String, from call: AgentCall, turn: ClaudeTurn, settings: AgentSettings, readsAfter: Bool) async -> AgentReply {
        let memory = agentMemories.memory(of: call.session), list = call.id?.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")) ?? "", started = LiveClock.nowMs(), additions = turn.additions
        func same(_ label: String) -> Bool { plainBlanks(label).caseInsensitiveCompare(plainBlanks(option)) == .orderedSame }
        let look = AgentCall(tool: .look, client: "", session: call.session)
        _ = await lookAround(look, settings: settings)
        // What says so already is no option of this list.
        let before = Set(memory.shownIds { same($0.label) })
        var open = call
        open.tool = .click
        let opened = await runStep(open, turn: turn, settings: settings, readsAfter: false)
        guard !opened.isError else { return opened }
        while LiveClock.nowMs() - started < 3000, !turn.ended {
            guard case let window = await lookAround(look, settings: settings), !window.isError else { break }
            let found = memory.shownIds { same($0.label) }.filter { $0 != list && !before.contains($0) }
            guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
            if let id = found.last {
                var pick = call
                (pick.tool, pick.id, pick.value) = (.click, id, nil)
                return await runStep(pick, turn: turn, settings: settings, readsAfter: readsAfter)
            }
            try? await Task.sleep(for: .milliseconds(120))
        }
        let window = await lookAround(look, settings: settings)
        return AgentReply("The list has no option that says exactly \u{201C}\(option)\u{201D}. It is open now: click one by its id.\n" + (window.isError ? "" : turn.news(in: window.text)), isError: true)
    }

    /// The same list on the next page of the site: ten ads, one after the other.
    private func listKey(_ list: Element, pid: Int32) -> String { "\(pageHost(pid: pid) ?? "")|\(list.label)" }

    /// Letters choose in a list of a page without opening it. Open, its menu is one of macOS and takes the front from the person.
    /// Each letter chooses something, and a page can act on it at once: on the way to "Deutsch" it would hear "Dansk". So only
    /// when the options are known from the last time, and the first letter leads straight there. nil: chosen as before.
    private func chooseWithKeys(_ option: String, from call: AgentCall, turn: ClaudeTurn, readsAfter: Bool, settings: AgentSettings) async -> AgentReply? {
        // An option that pays or deletes is a step with a question, as when it is clicked.
        guard call.risky != true, !PirxCore.needsConfirmation(task: "", label: option), !costsMoneyOrAccount(option) else { return nil }
        let memory = agentMemories.memory(of: call.session)
        guard behindApp != nil, option.count <= 60, let place = memory.place, let id = call.id, let list = memory.control(id.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")))?.element, isInWebArea(list), let ref = list.ref,
            let browser = bundleIdentifier(pid: place.pid)?.lowercased(), WebAccessibility.chromiumBrowsers.contains(where: browser.hasPrefix), !browser.hasPrefix("org.mozilla"),
            directRefusal(place, turn: turn) == nil, followWindow(pid: place.pid) == nil, let poster = liveInput().poster as? CGEventPoster else { return nil }
        guard let current = TargetReader.text(ref.element, "AXValue").nonEmpty, let known = withLock({ listOptions[listKey(list, pid: place.pid)] }), current == option || PageInput.leadsStraight(to: option, from: current, in: known) else { return nil }
        if AXActions.shows(option, in: ref.element) == true { return AgentReply("It says \u{201C}\(option)\u{201D} already.") }
        AXUIElementSetAttributeValue(ref.element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        try? await Task.sleep(for: .milliseconds(60))
        guard AXActions.isInFocus(ref.element) else { return nil }
        guard poster.typeInPage(option, pid: pid_t(place.pid), while: { !turn.ended && !turn.isHeld }) else { return nil }
        for _ in 0..<15 {
            if AXActions.shows(option, in: ref.element) == true {
                turn.noteActed()
                turn.steps.append(Step(title: L("Ustaw „\(list.label)” na \(option)"), status: .completed))
                send(.stepsUpdated(turn.steps))
                actionLog.record(ActionLogEntry(request: withLoggedText(), action: "set", target: "\(list.label): \(option)", app: place.app, result: "done"))
                guard readsAfter else { return AgentReply("Chosen: \(option).") }
                let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
                return AgentReply("Chosen: \(option).\n" + (window.isError ? "" : turn.news(in: window.text)))
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
        return nil
    }

    /// As with the keyboard alone: open the list, type the name, Return. For
    /// lists that take a click on an option and do nothing, as in Firefox.
    private func chooseByTyping(_ option: String, from call: AgentCall, list: AXRef, turn: ClaudeTurn, settings: AgentSettings) async -> Bool {
        var open = call
        open.tool = .click
        guard let place = agentMemories.memory(of: call.session).place,
            await !runStep(open, turn: turn, settings: settings, readsAfter: false).isError, directRefusal(place, turn: turn) == nil
        else { return false }
        try? await Task.sleep(for: .milliseconds(250))
        // Only into the open list: anywhere else single letters can be commands.
        let shown = (try? PirxCore.liveTree(frontPid: place.pid))?.elements ?? []
        guard shown.contains(where: { $0.role.hasPrefix("AXMenuItem") && $0.label.caseInsensitiveCompare(option) == .orderedSame }) else { return false }
        for character in option {
            guard !turn.ended, !turn.isHeld, directRefusal(place, turn: turn) == nil else { return false }
            typeKeys(String(character))
            try? await Task.sleep(for: .milliseconds(15))
        }
        try? await Task.sleep(for: .milliseconds(150))
        var enter = call
        (enter.tool, enter.id, enter.keys) = (.press, nil, "return")
        guard await !runStep(enter, turn: turn, settings: settings, readsAfter: false).isError else { return false }
        for _ in 0..<20 {
            if AXActions.shows(option, in: list.element) == true { return true }
            try? await Task.sleep(for: .milliseconds(30))
        }
        return false
    }

    private func runStep(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings, readsAfter: Bool = true) async -> AgentReply {
        let token = call.session ?? ""
        let memory = agentMemories.memory(of: call.session), additions = turn.additions
        let step: AgentTask
        do {
            step = try await self.step(for: call, settings: settings, memory: memory)
        } catch {
            turn.failedAtMs = LiveClock.nowMs()
            return AgentReply((error as? Refusal)?.text ?? "\(error)", isError: true)
        }
        if case .type(_, let field?)? = step.plan.first(where: { if case .type = $0 { true } else { false } }), isSecureField(role: field.role, subrole: field.ref.map { TargetReader.text($0.element, "AXSubrole") }) {
            return AgentReply("Passwords are never typed by you. `sign_in` fills in one from the vault, `new_account` makes a new one; any other the person types.", isError: true)
        }
        if case .click(let element, _, _)? = step.plan.first, turn.isStuck(on: element) {
            turn.failedAtMs = LiveClock.nowMs()
            return AgentReply(
                "Not done: you have selected and unselected \u{201C}\(element.label.prefix(80))\u{201D} already, and it is still here. Look at what is selected now "
                    + "and at what the last action did, then take another way (search, select all, a menu command) or tell the person.", isError: true
            )
        }
        if case .click(let element, _, _)? = step.plan.first, PageChallenge.isTest(element.label), isInWebArea(element) {
            turn.failedAtMs = LiveClock.nowMs()
            return AgentReply(Self.forThePerson, isError: true)
        }
        // Scrolling, keys and typing may be meant again and again; the same click may not.
        if case .click = step.main, step.gesture == nil, !turn.isInBatch, turn.isLoop(step.title) {
            turn.failedAtMs = LiveClock.nowMs()
            return AgentReply("Not done: this same click has changed nothing three times. Take another way, or tell the person what is in the way.", isError: true)
        }
        if let text = call.text, call.tool == .type, holdsCardNumber(text) {
            return AgentReply("Card numbers are typed by the person. Ask them to do it.", isError: true)
        }
        return await withTaskCancellationHandler {
            turn.workedIn = step.target.pid
            guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
            turn.put(.step(step))
            turn.typedOtherwise = false
            var reply = await withPlace(step.reply(), of: step)
            if turn.typedOtherwise { reply.text += "\nThe field does not say it exactly as you gave it: words may be missing or in another order. Compare before you go on." }
            if reply.isError { turn.failedAtMs = LiveClock.nowMs() } else {
                turn.noteActed()
                noteForRecipe(call, on: call.id.flatMap { memory.control($0.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")))?.element }, turn: turn, reply: reply)
            }
            if !reply.isError {
                for action in step.plan {
                    if case .open(let app) = action { reply.text += AppHints.shared.words(for: app.bundleId) }
                    if case .openURL(let url, _) = action, let host = URL(string: url)?.host()?.lowercased() { reply.text += AppHints.shared.words(for: nil, site: host) }
                }
            }
            guard readsAfter, !turn.hasMore, !turn.ended else { return reply }
            // Its lists name every folder of the person, and nobody has to read them to choose a file.
            if case .click? = step.plan.last, !reply.isError, await asksForFile(pid: step.target.pid) {
                return AgentReply(reply.text + "\n\(step.target.appName) asks for a file now: `choose_file` with its full path.")
            }
            let looked = LiveClock.nowMs()
            let look = AgentCall(tool: .look, client: "", session: token)
            var window = await lookAround(look, settings: settings)
            // An app that is still opening has nothing to show yet.
            if case .open? = step.plan.first {
                while window.isError || window.text.contains("shows no controls and no text"), LiveClock.nowMs() - looked < 2500, !turn.ended {
                    try? await Task.sleep(for: .milliseconds(120))
                    window = await lookAround(look, settings: settings)
                }
            }
            BrainTrace.note("  odczyt okna, \(window.text.count) znaków", since: looked)
            if !window.isError, step.main.shouldShow, turn.isSame(window.text) || !turn.hasNews(window.text) {
                // A page can take a moment to answer.
                try? await Task.sleep(for: .milliseconds(700))
                window = await lookAround(look, settings: settings)
                if !window.isError, turn.isSame(window.text) {
                    if !reply.text.contains(NOTHING_CHANGED) { reply.text += "\n" + SAME_AS_BEFORE }
                    return reply
                }
            }
            if !window.isError {
                // The step ended before the next page had its name.
                if let title = window.text.firstMatch(of: /(?m)^Window: (.+)$/)?.output.1 { reply.text.replace(/(?m)^(Behind the person's app, in: .+?, window \u{201C}).+(\u{201D}\.)$/) { "\($0.output.1)\(title.prefix(120))\($0.output.2)" } }
                let news = turn.news(in: window.text, afterScroll: call.tool == .scroll)
                if !news.isEmpty { reply.text += "\n" + news }
                if news.contains("The window now:") { reply.text += mapWords(pid: step.target.pid, turn: turn) }
            }
            return reply
        } onCancel: {
            // Nobody hears what becomes of it: it must not be done later.
            step.stopped = true
            step.end(with: ClaudeTurn.over)
            if turn.current === step, !turn.ended { cancelCurrentRequest() }
        }
    }
}

/// A tool of an add-on that Claude wants to use.
public struct ToolUse: Sendable, Equatable {
    /// "mcp__claude_ai_Gmail__search_threads"
    public let name: String
    /// What it is given, as JSON.
    public let input: String

    public init(name: String, input: String) { (self.name, self.input) = (name, input) }

    private var parts: [String] { name.components(separatedBy: "__") }
    /// "Gmail"
    public var addOn: String {
        guard parts.count >= 3 else { return "" }
        let server = parts[1].hasPrefix("claude_ai_") ? String(parts[1].dropFirst(10)) : parts[1]
        return server.replacingOccurrences(of: "_", with: " ")
    }
    /// "search threads"
    public var action: String { (parts.count >= 3 ? parts[2...].joined(separator: " ") : name).replacingOccurrences(of: "_", with: " ") }

    private static let reads: Set<String> = [
        "get", "list", "search", "read", "find", "fetch", "describe", "view", "show", "lookup", "count", "preview", "guide",
    ]
    private static let writes: Set<String> = [
        "send", "create", "update", "delete", "remove", "add", "set", "write", "edit", "move", "trash", "reply", "forward", "post", "publish",
        "upload", "import", "manage", "submit", "share", "revoke", "purge", "cancel", "apply", "restore", "complete", "assign", "save", "run",
        "execute", "query", "replace", "sync", "unsubscribe", "subscribe", "reset", "clear", "close", "open", "enable", "disable", "start", "stop",
        "make", "generate", "change", "rename", "copy", "mute", "block", "accept", "decline", "approve", "reject", "transfer", "book", "pay", "buy", "order", "invite", "merge", "archive", "label", "unlabel", "mark", "draft", "batch", "respond", "undo",
    ]
    /// By its name it only reads. Anything unclear counts as a change.
    public var onlyReads: Bool {
        let words = action.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        return words.contains(where: Self.reads.contains) && !words.contains(where: Self.writes.contains)
    }
}

/// The tools the person allowed for good: only ones that read.
public struct AllowedTools: Sendable {
    private static let key = "pirx.allowedTools"
    nonisolated(unsafe) private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var names: [String] { defaults.stringArray(forKey: Self.key) ?? [] }
    public func allow(_ tool: ToolUse) { if tool.onlyReads, !names.contains(tool.name) { defaults.set(names + [tool.name], forKey: Self.key) } }
    public func remove(_ name: String) { defaults.set(names.filter { $0 != name }, forKey: Self.key) }
}

extension RealSession {
    /// Answer Claude Code in the words it expects of a permission tool.
    private func consent(to tool: ToolUse, turn: ClaudeTurn) async -> AgentReply {
        var isAllowed = tool.onlyReads && (allowedTools.names.contains(tool.name) || turn.allowsTool(tool.name))
        if !isAllowed, let askConsent {
            switch await askConsent(tool) {
            case .always:
                allowedTools.allow(tool)
                isAllowed = true
            case .once:
                if tool.onlyReads { turn.allowTool(tool.name) }
                isAllowed = true
            case .showOnly: break
            }
        }
        // Stopped while the question was open.
        if turn.ended { isAllowed = false }
        let input = (try? JSONSerialization.jsonObject(with: Data(tool.input.utf8))) ?? [String: Any]()
        // An add-on gets what the model asks it, and the model gets its answer.
        if isAllowed { turn.sent.add(tool.addOn) }
        let answer: [String: Any] = isAllowed
            ? ["behavior": "allow", "updatedInput": input]
            : ["behavior": "deny", "message": "The person said no. Do not try it another way."]
        let text = (try? JSONSerialization.data(withJSONObject: answer)).map { String(decoding: $0, as: UTF8.self) }
        return AgentReply(text ?? "{\"behavior\":\"deny\",\"message\":\"\"}")
    }
}

extension AgentSocket {
    public static func ownURL() -> URL {
        copyFolder.appendingPathComponent("own.sock")
    }
}

/// "Done" alone would say more than is known.
let SAME_AS_BEFORE = "But the window says the same as before. Either the step did nothing, or what it does shows elsewhere or later: `wait` for it, or look at the place it is about, before you count on it."

extension PlannedAction {
    /// Whether something in the window should be different after it. The cursor, a copy and a selection do not show in its text.
    var shouldShow: Bool {
        switch self {
        case .click(let element, _, _): !AXActions.isTextField(element)
        case .clickPoint, .scroll, .type: true
        case .press(let combo): ["return", "enter", "space", "escape", "delete"].contains(combo.key) || combo.modifiers.contains("command") && !["a", "c"].contains(combo.key) && combo.key.count == 1
        default: false
        }
    }
}

/// A step in Polish, for the person.
public func stepWords(_ action: PlannedAction) -> String {
    func named(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return L("„\(line.count > 48 ? line.prefix(48) + "…" : line)”")
    }
    switch action {
    case .click(let element, _, _): return (element.menu == nil ? L("Kliknij") : L("Wybierz")) + " " + named(element.shownName)
    case .clickPoint(_, _, let target): return L("Kliknij") + " " + named(target)
    case .press(let combo): return L("Naciśnij \(combo.display)")
    case .type(let text, let into): return L("Wpisz") + " " + (into?.role == SECURE_TEXT_ROLE ? L("hasło") : named(text))
    case .scroll(let direction, _, _): return direction == .up ? L("Przewiń w górę") : L("Przewiń w dół")
    case .drag(let lines, let element):
        return lines.count == 1 && lines[0].count == 1 ? L("Przeciągnij \(named(element.label))") : L("Rysuj")
    case .open(let app): return L("Otwórz \(app.name)")
    case .openURL(let url, _): return L("Otwórz \(URL(string: url)?.host() ?? url)")
    case .point(_, _, _, let target): return L("Wskaż \(named(target))")
    case .highlight(let text, _, _, _, _): return L("Zaznacz \(named(text))")
    case .answer: return L("Odpowiedz")
    case .decline, .ask: return L("Zapytaj")
    }
}

/// Czasy narzędzi na stderr, gdy ustawiono PIRX_TRACE.
enum BrainTrace {
    static let isOn = ProcessInfo.processInfo.environment["PIRX_TRACE"] != nil

    static func note(_ what: String, since began: Double) {
        guard isOn else { return }
        let text = String(format: "%.3f [czas] %@: %.0f ms\n", Date().timeIntervalSince1970, what, LiveClock.nowMs() - began)
        FileHandle.standardError.write(Data(text.utf8))
    }
}

extension String {
    fileprivate func commonSuffix(with other: String) -> String {
        String(String(reversed()).commonPrefix(with: String(other.reversed())).reversed())
    }
}
