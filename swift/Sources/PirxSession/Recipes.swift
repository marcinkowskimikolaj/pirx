import AppKit
import PirxCore

// ---------------------------------------------------------------------------
// Recipes — a saved request done again without the model
//
// The first time the model works out a saved request. If it says that the same
// steps will do next time, they are kept: by the role and name of each control,
// never by a place on the screen. Next time they run at once, each with all the
// checks and questions of any other step. When one does not fit any more, the
// model takes over from there. The idea is Freefall's routines (MIT).
// ---------------------------------------------------------------------------

/// The number of a payment card: written in one piece or in groups as on the card, begun as a card begins, and right by its check digit.
/// Dates, amounts and numbers of flights in a row are none.
func holdsCardNumber(_ text: String) -> Bool {
    text.matches(of: /(?:\d{13,19}|\d{4}[ -]\d{4}[ -]\d{4}[ -]\d{1,7}|\d{4}[ -]\d{6}[ -]\d{4,5})/.wordBoundaryKind(.simple)).contains { match in
        let digits = match.output.compactMap(\.wholeNumberValue)
        let sum = digits.reversed().enumerated().reduce(0) { sum, next in
            let doubled = next.offset % 2 == 1 ? next.element * 2 : next.element
            return sum + (doubled > 9 ? doubled - 9 : doubled)
        }
        return sum % 10 == 0 && Set(digits).count > 1 && (2...6).contains(digits[0])
    }
}

public struct Recipe: Codable, Sendable, Equatable {
    struct Step: Codable, Sendable, Equatable {
        var call: AgentCall
        /// The control: found again by these, in the window as it is then.
        var role: String?
        var label: String?
        var menu: [String]?
        /// The app it was done in; nil for what brings its own.
        var app: String?
        /// The screen showed nothing of it the first time either.
        var showsNothing: Bool?
        /// A new file was made there: the next one is none to look for.
        var saves: Bool?
        /// The field has no name and is called by what is in it, as the page of a document: the only one of its kind there.
        var isOnly: Bool?
        /// Only the name of the file has changed: it may be in another folder.
        var mayMove: Bool?
        /// Several are called so: the one in the row that says this.
        var row: String?
    }
    public var request: String
    /// The app or site it starts in.
    var start: String?
    var steps: [Step]
    /// How often in a row it did not get to its end.
    var failures: Int?
    /// The person has shown it: only they throw it away.
    var isShown: Bool?
    public var count: Int { steps.count }
}

public final class Recipes: @unchecked Sendable {
    public static let shared = Recipes()
    /// What the model ends its answer with when the steps can be done again as they are.
    static let marker = "POWTARZALNE"
    static let maxSteps = 40
    private let file: URL
    private let lock = NSLock()

    public init(file: URL? = nil) { self.file = file ?? dataFolder.appendingPathComponent("przepisy.json") }

    private static func key(_ request: String) -> String { foldedWords(request).joined(separator: " ") }
    private func read() -> [String: Recipe] {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: Recipe].self, from: $0) } ?? [:]
    }
    private func change(_ body: (inout [String: Recipe]) -> Void) {
        lock.withLock {
            var all = read()
            body(&all)
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(all).write(to: file, options: .atomic)
        }
    }

    public func recipe(for request: String) -> Recipe? { lock.withLock { read()[Self.key(request)] } }
    func keep(_ recipe: Recipe) { change { $0[Self.key(recipe.request)] = recipe } }
    /// Whether the model has added to the steps that were right, and did none of them again: a way with a step twice would do it twice each time.
    static func mends(_ steps: [Recipe.Step], from done: Int) -> Bool {
        func same(_ a: Recipe.Step, _ b: Recipe.Step) -> Bool {
            a.label == b.label && a.role == b.role && a.row == b.row && a.call.tool == b.call.tool && a.call.text == b.call.text && a.call.url == b.call.url && a.call.keys == b.call.keys && a.call.value == b.call.value && a.call.file == b.call.file
        }
        return steps.count > done && !steps[done...].contains { new in steps[..<done].contains { same($0, new) } }
    }
    /// It stopped on the way. Once can be a slow page or a question of macOS; the second time the place has changed.
    func noteFailure(of request: String) {
        change { all in
            guard var recipe = all[Self.key(request)] else { return }
            recipe.failures = (recipe.failures ?? 0) + 1
            all[Self.key(request)] = recipe.isShown != true && recipe.failures! > 1 ? nil : recipe
        }
    }
    func noteSuccess(of request: String) { if recipe(for: request)?.failures != nil { change { $0[Self.key(request)]?.failures = nil } } }
    public func forget(_ request: String) { change { $0[Self.key(request)] = nil } }

    /// The answer without the marker, and whether it was there.
    static func split(_ said: String) -> (text: String, isRepeatable: Bool) {
        let lines = said.split(separator: "\n", omittingEmptySubsequences: false)
        let kept = lines.filter { $0.trimmingCharacters(in: .whitespaces) != marker }
        return (kept.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), kept.count < lines.count)
    }

    static func question(for form: SavedForm) -> String {
        guard !form.values.isEmpty else { return question }
        let now = form.values.map { "\($0.key) = „\($0.value)”" }.sorted().joined(separator: ", ")
        return """


            To zapisane polecenie z lukami („\(form.template)”); tym razem: \(now). Następnym razem w lukach będzie co innego. Te wartości wpisuj i wybieraj dokładnie tak, jak są podane. \
            Jeśli wtedy wystarczą te same kroki z samymi podmienionymi wartościami, bez czytania czegokolwiek z ekranu i bez odpowiedzi do przekazania, \
            dopisz na samym końcu osobny wiersz: \(marker). W każdym innym razie go nie pisz.
            """
    }

    static let question = """


        To zapisane polecenie, które użytkownik będzie powtarzał. Jeśli następnym razem wystarczą dokładnie te same kroki (te same przyciski i te same teksty), \
        bez czytania czegokolwiek z ekranu i bez odpowiedzi do przekazania, dopisz na samym końcu osobny wiersz: \(marker). W każdym innym razie go nie pisz.
        """
}

extension RealSession {
    /// Remember a step that worked, so that it can be done again.
    func noteForRecipe(_ call: AgentCall, on element: Element?, turn: ClaudeTurn, reply: AgentReply? = nil) {
        guard turn.isRecording else { return }
        // Those are places on the screen.
        guard call.tool != .drag else { return turn.stopRecording() }
        var step = Recipe.Step(call: call)
        if reply?.text.contains(NOTHING_CHANGED) == true { step.showsNothing = true }
        if call.tool == .chooseFile, reply?.text.contains("is saved there") == true { step.saves = true }
        (step.call.id, step.call.session, step.call.name, step.call.steps) = (nil, nil, nil, nil)
        if let element {
            // A place in a picture or a field without a name is not found again.
            guard element.role != PLACE_ROLE, !element.label.isEmpty, element.label != "unnamed", element.role != SECURE_TEXT_ROLE else { return turn.stopRecording() }
            (step.role, step.label, step.menu) = (element.role, element.label, element.menu)
            if AXActions.isNamedByContent(element) { step.isOnly = true }
        } else if call.x != nil || [.click, .type, .drag, .set, .select].contains(call.tool) {
            return turn.stopRecording()
        }
        if ![.open, .script].contains(call.tool) || call.file != nil && call.tool != .open, let place = agentMemories.memory(of: call.session).place { step.app = bundleIdentifier(pid: place.pid) }
        turn.record(step)
    }

    /// Do the steps of `recipe`. Returns how many worked; all of them: it is done.
    func replay(_ recipe: Recipe, turn: ClaudeTurn, settings: AgentSettings) async -> Int {
        turn.followsRecipe = true
        defer { turn.followsRecipe = false }
        let done = await follow(recipe, turn: turn, settings: settings)
        await returnFocus()
        if done < recipe.steps.count { BrainTrace.note("ZNANA DROGA stanęła na kroku \(done + 1) z \(recipe.steps.count): \(recipe.steps[done].call.tool.rawValue) \(recipe.steps[done].label ?? "")", since: LiveClock.nowMs()) }
        return done
    }

    private func follow(_ recipe: Recipe, turn: ClaudeTurn, settings: AgentSettings) async -> Int {
        let memory = agentMemories.memory(of: brainToken), additions = turn.additions
        /// The place has changed, unless somebody stopped the search.
        func lost(_ index: Int) -> Int {
            if !turn.ended, !Task.isCancelled, turn.additions == additions { turn.wayStop = .lost }
            return index
        }
        turn.wayStop = nil
        for (index, step) in recipe.steps.enumerated() {
            guard !turn.ended, turn.additions == additions else { return index }
            var call = step.call
            call.session = brainToken
            guard await isIn(step.app, memory: memory, turn: turn) else { return lost(index) }
            if let role = step.role, let label = step.label {
                guard let id = await find(role: role, label: label, menu: step.menu, isOnly: step.isOnly == true, row: step.row, memory: memory, turn: turn) else { return lost(index) }
                call.id = id
            }
            if step.mayMove == true, step.saves != true, let file = call.file {
                guard let found = await FileSearch.only(file) else { return lost(index) }
                call.file = found
            }
            // Finding it takes a while, in which "nie wysyłaj" can come.
            guard !turn.ended, turn.additions == additions else { return index }
            turn.isInBatch = index < recipe.steps.count - 1
            defer { turn.isInBatch = false }
            let reply = await doAgain(call, turn: turn, settings: settings)
            if reply.isError { BrainTrace.note("  krok \(index + 1): \(reply.text.prefix(160))", since: LiveClock.nowMs()) }
            // "Done" is only said of what can be seen to have worked.
            guard !reply.isError else {
                // A no of the person, a question of macOS or another session say nothing about the way.
                if !turn.ended, turn.additions == additions, !["person", "macOS", "another session"].contains(where: reply.text.replacingOccurrences(of: "the person's app, in:", with: "").contains) { turn.wayStop = .still }
                return index
            }
            guard step.showsNothing == true || !reply.text.contains(NOTHING_CHANGED) else {
                turn.wayStop = .still
                return index
            }
        }
        return recipe.steps.count
    }

    /// Whether the next step would land in the app it was learned in. Behind the
    /// person that app is taken up again; in front of them it has to be there.
    private func isIn(_ app: String?, memory: AgentMemory, turn: ClaudeTurn) async -> Bool {
        guard let app, let place = memory.place, bundleIdentifier(pid: place.pid) != app else { return true }
        guard turn.staysBehind, let running = NSRunningApplication.runningApplications(withBundleIdentifier: app).first, let name = running.localizedName,
            liveSettings.blockedApps[app] == nil, !isOffLimitsForAgents(name: name, bundleId: app)
        else { return false }
        var look = AgentCall(tool: .look, client: "", session: brainToken)
        look.app = name
        return await !answerOwn(look, token: brainToken ?? "", isInternal: true).isError && memory.place?.pid == running.processIdentifier
    }

    /// The one control that is called so now; nil when there is none or more than one.
    private func find(role: String, label: String, menu: [String]?, isOnly: Bool, row: String?, memory: AgentMemory, turn: ClaudeTurn) async -> String? {
        let began = LiveClock.nowMs()
        repeat {
            guard let place = memory.place else { return nil }
            let found: [Element]
            if let menu {
                found = agentMenuCommands(pid: place.pid).filter { $0.menu == menu && $0.label == label }
            } else {
                let reading = await readWindow(TargetInfo(appName: place.app, pid: place.pid))?.reading
                found = (reading?.controls ?? []).filter { _, it in it.role == role && (isOnly ? AXActions.hasNoName(it) : it.label == label) && it.menu == nil }
                    .filter { index, _ in row.map { reading?.texts(inRowOf: index).contains($0) == true } ?? true }.map(\.element)
            }
            if found.count == 1, found[0].enabled { return memory.id(of: found[0], in: place) }
            if found.count > 1 { return nil }
            try? await Task.sleep(for: .milliseconds(80))
        } while LiveClock.nowMs() - began < 2500 && !turn.ended
        if BrainTrace.isOn, let place = memory.place, let reading = await readWindow(TargetInfo(appName: place.app, pid: place.pid))?.reading {
            BrainTrace.note("  nie ma „\(label)” (\(role)); jest: \(reading.controls.map { "\($0.element.role) „\($0.element.label.prefix(40))”\($0.element.enabled ? "" : " nieaktywny")" }.suffix(20).joined(separator: ", "))", since: LiveClock.nowMs())
        }
        return nil
    }
}

extension Recipes {
    /// A way nobody has shown: Pirx writes `lines` into a text file in TextEdit and saves it. For someone who has no model yet.
    public func keepDemo(_ request: String, file: String, lines: [String]) {
        func step(_ tool: AgentCall.Tool, _ fill: (inout AgentCall) -> Void) -> AgentCall {
            var call = AgentCall(tool: tool, client: "")
            fill(&call)
            return call
        }
        let app = "com.apple.TextEdit"
        keep(Recipe(request: request, start: nil, steps: [.init(call: step(.open) { ($0.app, $0.file) = ("TextEdit", file) })] + lines.map { line in
            .init(call: step(.type) { ($0.text, $0.at) = ("\n" + line, "end") }, role: "AXTextArea", label: "", app: app, isOnly: true)
        } + [.init(call: step(.press) { $0.keys = "cmd+s" }, app: app, showsNothing: true)]))
    }
}

extension WindowReading {
    var controls: [(index: Int, element: Element)] { items.enumerated().compactMap { index, item in if case .control(let element, _) = item { (index, element) } else { nil } } }

    /// What stands in the same row of a table or list. Many pages draw their rows and call them nothing: there it is what stands on the same line.
    func texts(inRowOf index: Int) -> [String] {
        guard let start = rowStarts.filter({ $0 <= index }).max() else {
            guard case .control(let control, _) = items[index], control.height > 0 else { return [] }
            let line = (control.y - 4)...(control.y + control.height + 4)
            return items.enumerated().compactMap { other, item in
                switch item {
                case .text(let text, let place): place.map { line.contains($0.midY) } == true ? text : nil
                case .control(let element, _): other != index && element.role == "AXLink" && element.height > 0 && line.contains(element.center.y) ? element.label : nil
                }
            }
        }
        let end = rowStarts.filter { $0 > index }.min() ?? items.count
        return items[start..<end].compactMap { item in
            switch item {
            case .text(let text, _): text
            case .control(let element, _): element.role == "AXLink" || element.role == "AXStaticText" ? element.label : nil
            }
        }
    }
}
