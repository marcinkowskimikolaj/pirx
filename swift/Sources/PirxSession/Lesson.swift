import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// Lesson — the person does something once, and Pirx can do it again
//
// What is kept are the same steps a model would have taken: which control, by
// its name, and what was typed. Never places on the screen, never keys one by
// one, and nothing about a password. `Watching.swift` sees the clicks and
// keys; here they become steps.
// ---------------------------------------------------------------------------

/// A control the person has used, as the window named it just before.
public struct SeenControl: Sendable {
    var element: Element
    /// The bundle id of its app, and its name for people.
    var app: String
    var appName: String
    var value: String?
    /// How many of the window are called so, and what tells this one apart: a text of its row.
    var namesakes = 1
    var row: String?
    /// It stands in a row of a table or list.
    var isInRow = false
    /// A part of the page, and not a button of the browser around it.
    var isInPage = false
    var isInBrowser = false
    /// A field that has no name and is called by what is in it.
    var isOnly = false
    var takesText: Bool { fieldRoles.contains(element.role) && !isList }
    /// A list of a page that is only called a field.
    var isList = false
}

public struct Lesson: Sendable {
    public enum Problem: String, Sendable {
        case password, card, middle, date, unnamed, namesakes, drag, rightClick, saving, tooLong, file

        public var words: String {
            switch self {
            case .password: L("Haseł nie zapamiętuję. Zaloguj się najpierw, a potem pokaż resztę.")
            case .card: L("Numerów kart nie zapamiętuję. Pokaż to bez płacenia.")
            case .middle: L("Zmiany w środku tekstu nie umiem powtórzyć. Dopisz nowe na końcu.")
            case .date: L("Tej daty nie umiem odczytać.")
            case .unnamed: L("Kliknąłeś coś, co nie ma nazwy, więc następnym razem bym tego nie znalazł.")
            case .namesakes: L("Kilka przycisków nazywa się tak samo i nie wiem, który wybrać.")
            case .drag: L("Przeciągania nie umiem jeszcze powtórzyć.")
            case .rightClick: L("Menu pod prawym przyciskiem nie umiem jeszcze powtórzyć. Spróbuj tego samego z paska menu.")
            case .saving: L("Zapisywania w nowym miejscu nie umiem jeszcze powtórzyć.")
            case .tooLong: L("To więcej niż 40 kroków. Podziel to na dwie części.")
            case .file: L("Nie widziałem, który plik wybierasz.")
            }
        }
    }

    private(set) var steps: [Recipe.Step] = []
    /// The first thing that cannot be done again; with it the lesson is not kept.
    public private(set) var problem: Problem?
    /// Values that can be another next time, with what the field is called.
    private(set) var values: [(name: String, value: String)] = []
    /// The field the person is in, what it said before, and what it says now.
    private(set) var field: SeenControl?
    private var before = "", now = ""
    /// A list of choices that is open.
    private(set) var list: SeenControl?
    private var chosen: String?
    /// Something of the browser was used: where that leads to is one step, `open`.
    private(set) var leavesPage = false
    private var address: String?
    /// ⌘C was pressed here, so ⌘V puts in something else each time.
    private var hasCopied = false
    /// The last click was on nothing that has a name.
    private var hasMissed = false
    /// The document each app shows; it is opened again before the first step in it.
    private var documents: [String: (file: String, appName: String, isOpen: Bool)] = [:]

    public init() {}
    public var count: Int { steps.count }

    // MARK: What the person does

    mutating func click(_ control: SeenControl?, times: Int = 1, holding: String? = nil) {
        leaveField()
        guard let control else { return hasMissed = true }
        if control.element.role == SECURE_TEXT_ROLE { return fail(.password) }
        if control.isInBrowser, !control.isInPage, control.element.menu == nil {
            leavesPage = true
            return
        }
        if list != nil {
            if control.element.role == "AXMenuItem" { chosen = control.element.label }
            closeList()
            if control.element.role == "AXMenuItem" { return }
        }
        switch control.element.role {
        case "AXMenuBarItem": return
        case "AXPopUpButton" where control.element.menu == nil: (list, chosen) = (control, nil)
        case "AXDateField", "AXTimeField", "AXDateTimeArea": enter(control)
        case _ where control.takesText: enter(control)
        case "AXCheckBox", "AXSwitch":
            guard let on = control.element.on else { fallthrough }
            add(.set, control) { $0.value = on ? "off" : "on" }
        default:
            add(.click, control) { ($0.kind, $0.holding) = (times == 2 ? "double" : nil, holding) }
        }
    }

    mutating func enter(_ control: SeenControl) {
        guard control.element.role != SECURE_TEXT_ROLE else { return fail(.password) }
        (field, before, now) = (control, control.value ?? "", control.value ?? "")
    }

    /// The second of two clicks at one place.
    mutating func again(times: Int) {
        guard !hasMissed, field == nil, list == nil, let last = steps.last, last.call.tool == .click || last.call.value == "on" || last.call.value == "off" else { return }
        // "+" five times is five clicks; a file or a row is opened with two.
        if ["AXButton", "AXLink", "AXIncrementor", "AXMenuButton", "AXCheckBox", "AXSwitch", "AXRadioButton"].contains(last.role ?? "") {
            if last.call.tool == .click { append(last) } else { steps[steps.count - 1].call.value = last.call.value == "on" ? "off" : "on" }
        } else if times == 2 { steps[steps.count - 1].call.kind = "double" }
    }

    /// Something was used that cannot be named, and the window is another one since.
    mutating func missedSomething() { if hasMissed { fail(.unnamed) } }
    /// Letters that went to no field, such as "e" for archiving a mail.
    mutating func typedNowhere() { hasMissed = true }

    var text: String { now }
    var copies: Bool { hasCopied }

    /// What the open list says by now: it can be chosen from with the keyboard, too.
    mutating func listSays(_ option: String) { if list != nil { chosen = option } }

    mutating func closeList() {
        guard let open = list else { return }
        list = nil
        if let chosen, chosen != open.value { choose(chosen, in: open) }
    }

    /// What the field says by now.
    mutating func says(_ text: String) { if field != nil { now = text } }

    /// A key that is no letter in a field: "return", "cmd+s", "down".
    mutating func press(_ keys: String, app: String, isBrowser: Bool) {
        if keys == "return", let field {
            if field.isInBrowser, !field.isInPage {
                (self.field, leavesPage) = (nil, true)
                return
            }
            return leaveField(submits: true, app: app)
        }
        if keys == "cmd+c" || keys == "cmd+x" { hasCopied = true }
        if keys == "cmd+v", hasCopied, let field {
            // What was typed there before is a step of its own.
            leaveField()
            add(.click, field, showsNothing: true) { _ in }
        }
        // Tabs and addresses: only where they lead to matters.
        if isBrowser, ["cmd+t", "cmd+l", "cmd+n", "cmd+w", "cmd+r", "cmd+shift+t", "ctrl+tab", "cmd+[", "cmd+]"].contains(keys) {
            leaveField()
            leavesPage = true
            return
        }
        // On the way to an address: only the page it ends at counts.
        if leavesPage, isBrowser, !keys.contains("cmd") { return }
        // Letters, arrows and Return choose in the list; it is read once it has closed.
        if list != nil, !keys.contains("cmd") { return }
        leaveField()
        closeList()
        append(.init(call: Self.call(.press) { $0.keys = keys }, app: app))
    }

    /// ⌘A and ⌘C in `field`: next time there is something else in it to copy.
    mutating func copyAll(of control: SeenControl, app: String) {
        leaveField()
        add(.click, control, showsNothing: true) { _ in }
        for keys in ["cmd+a", "cmd+c"] { append(.init(call: Self.call(.press) { $0.keys = keys }, app: app, showsNothing: true)) }
        hasCopied = true
    }

    /// The page the browser shows now, once it stands still.
    mutating func shows(_ page: String, app: String, appName: String) {
        defer { address = page }
        guard address == nil && steps.isEmpty || leavesPage else { return }
        guard page != address else { return }
        // An empty tab is on the way to somewhere.
        guard page.hasPrefix("http") else { return }
        leavesPage = false
        if let last = steps.last?.call, last.tool == .open, last.url != nil { steps.removeLast() }
        append(.init(call: Self.call(.open) { ($0.app, $0.url) = (appName, page) }))
    }

    /// The window for files is gone, and `file` was chosen in it.
    mutating func chose(file: String?, app: String) {
        guard let file else { return fail(.file) }
        // Without the click that opens it the way leads nowhere.
        guard !hasMissed else { return fail(.unnamed) }
        // The window for files is one of macOS: the app itself looks the same after the click that opens it.
        nothingChanged()
        append(.init(call: Self.call(.chooseFile) { $0.file = file }, app: app))
        values.append((L("plik"), (file as NSString).lastPathComponent))
    }

    mutating func openedDocument(_ file: String, appName: String) {
        // The double click in Finder that opened it.
        if steps.last?.call.kind == "double", steps.last?.app == "com.apple.finder" { steps.removeLast() }
        append(.init(call: Self.call(.open) { ($0.app, $0.file) = (appName, file) }))
        values.append((L("plik"), (file as NSString).lastPathComponent))
    }

    /// The app shows this document. Nothing is noted until something is done in it.
    mutating func isAt(document file: String, app: String, appName: String) {
        if documents[app]?.file != file { documents[app] = (file, appName, steps.contains { $0.call.tool == .open && $0.call.file == file }) }
    }

    mutating func fail(_ why: Problem) { if problem == nil { problem = why } }

    /// The window said the same after the last step.
    mutating func nothingChanged() { if !steps.isEmpty { steps[steps.count - 1].showsNothing = true } }

    mutating func finish() {
        leaveField()
        closeList()
    }

    // MARK: Steps

    /// The person goes on to something else: what the field says now is one step.
    mutating func leaveField(submits: Bool = false, app: String = "") {
        guard let field else { return }
        self.field = nil
        // An address on its way.
        if field.isInBrowser, !field.isInPage { return }
        guard now != before else {
            if submits { append(.init(call: Self.call(.press) { $0.keys = "return" }, app: app)) }
            return
        }
        if ["AXDateField", "AXTimeField", "AXDateTimeArea"].contains(field.element.role) {
            guard let date = Self.isoDate(now) else { return fail(.date) }
            return add(.set, field, showsNothing: true) { $0.value = date }
        }
        let text = now, isLong = field.element.role == "AXTextArea" || field.isOnly
        // A long text that only grew: what was there stays, whatever it is next time. All of it put in again would undo what others have written since.
        let isAdded = !before.isEmpty && text.hasPrefix(before) && isLong
        guard isAdded || before.isEmpty || !isLong else { return fail(.middle) }
        guard !holdsCardNumber(text) else { return fail(.card) }
        let new = isAdded ? String(text.dropFirst(before.count)) : text
        add(.type, field) { ($0.text, $0.at, $0.submit) = (new, isAdded ? "end" : "all", submits ? true : nil) }
        values.append((field.isOnly ? "" : field.element.label, new.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private mutating func choose(_ option: String, in list: SeenControl) {
        guard option != list.value else { return }
        add(.set, list, showsNothing: true) { $0.value = option }
        values.append((list.element.label, option))
    }

    private mutating func add(_ tool: AgentCall.Tool, _ control: SeenControl, showsNothing: Bool? = nil, _ fill: (inout AgentCall) -> Void) {
        let element = control.element
        guard control.isOnly || !element.label.isEmpty && element.label != "unnamed" else { return fail(.unnamed) }
        // In a list of one the next one can be another: its row tells.
        let row = control.namesakes > 1 || control.isInRow ? control.row : nil
        guard control.namesakes < 2 || row != nil || element.menu != nil else { return fail(.namesakes) }
        append(.init(
            call: Self.call(tool, fill), role: element.role, label: control.isOnly ? "" : element.label, menu: element.menu, app: control.app, showsNothing: showsNothing,
            isOnly: control.isOnly ? true : nil, row: row
        ))
        if let row { values.append((L("wiersz"), row)) }
    }

    private mutating func append(_ step: Recipe.Step) {
        guard steps.count < Recipes.maxSteps else { return fail(.tooLong) }
        if let app = step.app, let there = documents[app], !there.isOpen {
            documents[app]?.isOpen = true
            openedDocument(there.file, appName: there.appName)
        }
        steps.append(step)
        hasMissed = false
    }

    private static func call(_ tool: AgentCall.Tool, _ fill: (inout AgentCall) -> Void) -> AgentCall {
        var call = AgentCall(tool: tool, client: "")
        fill(&call)
        return call
    }

    /// "21.01.2027, 14:05" as the page shows it is "2027-01-21 14:05" for `set`.
    static func isoDate(_ said: String) -> String? {
        let parts = said.split { !$0.isNumber }.map(String.init), hour = said.firstMatch(of: /(\d{1,2}):(\d{2})/)
        let time = hour.map { "\(String($0.output.1).leftPadded):\($0.output.2)" }
        // Half past two at night or in the afternoon: nobody guesses.
        guard !said.contains("_"), said.range(of: #"\b[AP]\.?M\b"#, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
        let numbers = hour == nil ? parts : Array(parts.dropLast(2))
        guard !numbers.isEmpty else { return time }
        guard numbers.count == 3, let year = numbers.first(where: { $0.count == 4 }) else { return nil }
        let rest = numbers.filter { $0 != year }
        guard rest.count == 2 else { return nil }
        // "03/04/2027" is in March or in April, as the browser likes.
        if said.contains("/"), numbers[0] != year, rest.allSatisfy({ (Int($0) ?? 0) <= 12 }), rest[0] != rest[1] { return nil }
        let isMonthFirst = numbers[0] == year || said.contains("/") && (Int(rest[1]) ?? 0) > 12, day = (isMonthFirst ? rest[1] : rest[0]).leftPadded, month = (isMonthFirst ? rest[0] : rest[1]).leftPadded
        return ["\(year)-\(month)-\(day)", time].compactMap { $0 }.joined(separator: " ")
    }

    // MARK: Keeping it

    /// "Faktura Nowak", when "Nowak" was typed, is a request called "Faktura" with a gap. nil: no name is left.
    func named(_ said: String) -> (name: String, form: SavedForm)? {
        var template = said.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .!„”\"“"))
        var given: [String: String] = [:], name = template
        // The longest first: "Nowak i Syn" before "Nowak".
        for one in values.sorted(by: { $0.value.count > $1.value.count }) where one.value.count > 1 {
            // A file is called without its ending: "Dodaj raport".
            for value in one.name == L("plik") ? [one.value, (one.value as NSString).deletingPathExtension] : [one.value] {
                let pattern = "(?<![\\p{L}\\p{N}{])" + NSRegularExpression.escapedPattern(for: value) + "(?![\\p{L}\\p{N}}])"
                guard value.count > 1, !given.values.contains(one.value), !given.values.contains(value), let place = template.range(of: pattern, options: [.regularExpression, .caseInsensitive, .diacriticInsensitive]) else { continue }
                var gap = Self.gapName(one.name), number = 2
                while given[gap] != nil { (gap, number) = ("\(Self.gapName(one.name)) \(number)", number + 1) }
                given[gap] = value
                template.replaceSubrange(place, with: "{\(gap)}")
                if let there = name.range(of: pattern, options: [.regularExpression, .caseInsensitive, .diacriticInsensitive]) { name.removeSubrange(there) }
                break
            }
        }
        var words = name.split { $0.isWhitespace || ",;:".contains($0) }.map(String.init)
        while let last = words.last, words.count > 1, ["dla", "do", "na", "od", "z", "za", "for", "to", "of", "from", "i", "and", "u", "w", "we", "przy", "at", "in", "by", "with", "ze", "o"].contains(last.lowercased()) { words.removeLast() }
        name = words.joined(separator: " ")
        return (2...60).contains(name.count) ? (name, SavedForm(template: template, values: given)) : nil
    }

    private static func gapName(_ label: String) -> String {
        let plain = label.lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " }.trimmingCharacters(in: .whitespaces)
        return plain.isEmpty ? L("tekst") : String(plain.prefix(30))
    }

    /// What to show when it is done: the steps, and how to name them.
    public var summary: String {
        let steps = words().enumerated().map { "\($0.offset + 1). \($0.element.prefix(1).uppercased())\($0.element.dropFirst())" }.joined(separator: "\n")
        let example = values.map(\.value).first { (2...30).contains($0.count) }
        return steps + "\n\n" + (example.map { L("Jak to nazwać? Na przykład „Dodaj \($0)”: to, co wpisałeś, będzie wtedy luką na następne.") } ?? L("Jak to nazwać? Na przykład „Raport”."))
    }

    /// The steps in words, for the person, and for a model that has to go on when one of them no longer works.
    func words() -> [String] {
        Recipe(request: "", start: nil, steps: steps).steps.map(\.words)
    }
}

extension String { var nonEmpty: String? { isEmpty ? nil : self } }
extension String { fileprivate var leftPadded: String { count == 1 ? "0" + self : self } }

extension Recipe.Step {
    var words: String {
        let what = (label ?? "").isEmpty ? L("pole") : L("„\(String(label!.prefix(60)))”"), at = row.map { L(" przy „\($0)”") } ?? ""
        return switch call.tool {
        case .open: L("otwórz \(call.file.map { ($0 as NSString).lastPathComponent } ?? call.url ?? call.app ?? "")")
        case .type: L("wpisz „\((call.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))” w \(what)") + (call.submit == true ? L(" i naciśnij Enter") : "")
        case .set: call.value == "on" ? L("zaznacz \(what)") : call.value == "off" ? L("odznacz \(what)") : L("ustaw \(what) na „\(call.value ?? "")”")
        case .press: L("naciśnij \(call.keys ?? "")")
        case .chooseFile: L("wybierz plik \(((call.file ?? "") as NSString).lastPathComponent)")
        default: L("kliknij \((menu ?? []).map { $0 + " › " }.joined())\(what)") + at
        }
    }
}

extension RealSession {
    /// Keep what the person has shown. The answer is what to tell them; `isKept` false: ask for another name, or nothing can be done.
    public func keep(_ lesson: Lesson, as said: String) -> (isKept: Bool, name: String, text: String) {
        guard let (name, form) = lesson.named(said) else { return (false, "", L("Podaj krótką nazwę, na przykład „Faktura”.")) }
        guard isTaken?(name, form.template) != true else { return (false, name, L("Masz już polecenie „\(name)”. Podaj inną nazwę.")) }
        let steps = Self.withApps(lesson.steps)
        // One sentence for the person, and after it the way for a model that has to go on from where the known one stopped.
        guard let open = Recipe(request: "", start: nil, steps: steps).opened(for: form) else { return (false, name, L("Nie wiem, co ma się zmieniać. Podaj nazwę bez tego, co wpisywałeś.")) }
        let text = (form.template + "\n" + L("Kroki: ") + open.steps.filter { $0.call.tool != .open || $0.call.url != nil || $0.call.file != nil }.map(\.words).joined(separator: "; ") + ".")
        var recipe = open
        (recipe.request, recipe.isShown) = (text, true)
        recipes.keep(recipe)
        requestMade?(name, text)
        let example = Gaps.names(in: form.template).isEmpty ? L("Od teraz wystarczy „\(name)”.") : L("Od teraz powiedz „\(name)” i to, co ma być w miejscu: \(Gaps.names(in: form.template).joined(separator: ", ")).")
        return (true, name, L("Zapisane jako „\(name)”.") + " " + example + " " + L("Kroki zobaczysz w Konfiguracji › Polecenia."))
    }
}
