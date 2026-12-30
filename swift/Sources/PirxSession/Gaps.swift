import AppKit
import PirxCore

// ---------------------------------------------------------------------------
// Gaps — one saved request for many clients and files
//
// "Wystaw fakturę dla {klient}" is one request with a gap. What fills it is
// read out of the words the person says, and the way it was done the first
// time is kept with the same gap in its steps: then it needs no model for the
// next client either.
// ---------------------------------------------------------------------------

/// A saved request as it was said this time.
public struct SavedForm: Sendable, Equatable {
    /// With its gaps: "Wystaw fakturę dla {klient}".
    public var template: String
    /// What fills them now.
    public var values: [String: String]
    public init(template: String, values: [String: String] = [:]) { (self.template, self.values) = (template, values) }
}

public enum Gaps {
    /// The names in braces, in their order, each once.
    public static func names(in text: String) -> [String] {
        text.matches(of: /\{([^{}\n]{1,40})\}/).map { String($0.output.1) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    public static func fill(_ text: String, with values: [String: String]) -> String {
        // In one go: a value with braces in it is no gap.
        text.replacing(/\{([^{}\n]{1,40})\}/) { values[String($0.output.1)] ?? String($0.output.0) }
    }

    /// What `said` puts into the gaps of `template`; nil when it is another request. Capitals and Polish letters do not matter.
    public static func values(of said: String, in template: String) -> [String: String]? {
        let names = names(in: template)
        guard !names.isEmpty else { return nil }
        let said = clean(said), plain = Array(fold(said)), given = Array(said)
        guard plain.count == given.count else { return nil }
        var pattern = "^", rest = clean(template)[...], order: [String] = []
        while let gap = rest.firstMatch(of: /\{([^{}\n]{1,40})\}/) {
            pattern += NSRegularExpression.escapedPattern(for: fold(String(rest[..<gap.range.lowerBound])))
            let name = String(gap.output.1)
            if let index = order.firstIndex(of: name) { pattern += "\\\(index + 1)" } else {
                order.append(name)
                pattern += "(.+?)"
            }
            rest = rest[gap.range.upperBound...]
        }
        pattern += NSRegularExpression.escapedPattern(for: fold(String(rest))) + "$"
        let text = String(plain)
        guard let found = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        var values: [String: String] = [:]
        for (index, name) in order.enumerated() {
            guard let range = Range(found.range(at: index + 1), in: text) else { return nil }
            let from = text.distance(from: text.startIndex, to: range.lowerBound), to = text.distance(from: text.startIndex, to: range.upperBound)
            let value = trimmed(String(given[from..<to]))
            guard !value.isEmpty, Self.names(in: value).isEmpty else { return nil }
            values[name] = value
        }
        return values
    }

    /// "Faktura: Nowak, 1200" for a request called "Faktura" with two gaps. What is missing is not in the answer; nil: something else was said.
    public static func values(after name: String, in said: String, for template: String) -> [String: String]? {
        // The whole sentence, when the way to do it stands on the lines after it: "Dodaj raport u Klienta C".
        let gaps = names(in: template)
        if let sentence = template.split(separator: "\n").first.map(String.init), sentence.count < template.count, names(in: sentence).count == gaps.count, let all = values(of: said, in: sentence) { return all }
        let called = foldedWords(name), all = said.split(whereSeparator: \.isWhitespace)
        guard !gaps.isEmpty, !called.isEmpty, foldedWords(all.prefix(called.count).joined(separator: " ")) == called else { return nil }
        var rest = trimmed(all.dropFirst(called.count).joined(separator: " "))
        // "Faktura dla Nowak"
        if let first = rest.split(separator: " ").first, ["dla", "do", "na", "od", "z", "for", "to", "of", "from"].contains(first.lowercased()), rest.contains(" ") { rest = trimmed(String(rest.dropFirst(first.count))) }
        guard !rest.isEmpty else { return [:] }
        let parts = gaps.count == 1 ? [rest] : rest.split(whereSeparator: { ",;".contains($0) }).map { trimmed(String($0)) }.filter { !$0.isEmpty }
        guard parts.count <= gaps.count else { return nil }
        return Dictionary(uniqueKeysWithValues: zip(gaps, parts))
    }

    private static func fold(_ text: String) -> String { String(text.map { character in let plain = foldPolish(String(character)); return plain.count == 1 ? plain.first! : character }) }
    private static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .!"))
    }
    private static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: CharacterSet(charactersIn: " :,;„”\"“")) }
}

extension Recipe {
    /// A file in it stands in a folder the way knows, and only its name is the gap.
    public func knowsFolder(of gap: String) -> Bool { steps.contains { $0.call.file?.hasSuffix("/{\(gap)}") == true } }

    /// The same way with gaps where the values stand; nil when one of them is in no step, so that the next one would change nothing.
    func opened(for form: SavedForm) -> Recipe? {
        guard !form.values.isEmpty else { return self }
        // Two gaps with the same words in them cannot be told apart.
        guard Set(form.values.values.map(foldPolish)).count == form.values.count else { return nil }
        var used: [String: Set<Int>] = [:], recipe = self
        // The longest first: "Nowak i Syn" before "Nowak".
        for (name, value) in form.values.sorted(by: { $0.value.count > $1.value.count }) {
            for index in recipe.steps.indices {
                // A script is a program: nothing said is ever put into one.
                if recipe.steps[index].call.code?.range(of: value, options: .caseInsensitive) != nil { return nil }
                recipe.steps[index].change { text, isAddress in
                    let new = Self.replace(value, in: text, with: "{\(name)}", isAddress: isAddress)
                    if new != text { used[name, default: []].insert(index) }
                    return new
                }
            }
        }
        // "1" can be the amount in one field and a discount in the next: nobody can tell which of them changes.
        let isClear = form.values.allSatisfy { name, value in value.count > 2 && value.contains(where: \.isLetter) || (used[name]?.count ?? 0) < 2 }
        return used.count == form.values.count && isClear ? recipe : nil
    }

    /// Ready to be done with these values.
    func filled(with values: [String: String]) -> Recipe {
        guard !values.isEmpty else { return self }
        var recipe = self
        for index in recipe.steps.indices {
            let file = (recipe.steps[index].call.file ?? "") as NSString
            recipe.steps[index].mayMove = !Gaps.names(in: file.lastPathComponent).isEmpty && Gaps.names(in: file.deletingLastPathComponent).isEmpty
            recipe.steps[index].change { text, given in
                // A gap can be the whole address.
                let isAddress = given && Gaps.fill(text, with: values.mapValues { _ in "" }).contains("://")
                return Gaps.fill(text, with: isAddress ? values.mapValues { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? $0 } : values)
            }
            // "{plik}.pdf" given a name that has its ending already.
            if let full = recipe.steps[index].call.file, case let ending = "." + (full as NSString).pathExtension, ending.count > 1, full.lowercased().hasSuffix((ending + ending).lowercased()) {
                recipe.steps[index].call.file = String(full.dropLast(ending.count))
            }
        }
        return recipe
    }

    /// As words of their own: "Jan" is not in "Janusz".
    private static func replace(_ value: String, in text: String, with gap: String, isAddress: Bool) -> String {
        let forms = isAddress ? [value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? value, value.replacingOccurrences(of: " ", with: "+"), value] : [value]
        for form in forms {
            let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: form) + "(?![\\p{L}\\p{N}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { continue }
            let new = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: NSRegularExpression.escapedTemplate(for: gap))
            if new != text { return new }
        }
        return text
    }
}

extension Recipe.Step {
    /// Every text in which a value can stand, but no script.
    fileprivate mutating func change(_ body: (_ text: String, _ isAddress: Bool) -> String) {
        call.text = call.text.map { body($0, false) }
        call.value = call.value.map { body($0, false) }
        call.file = call.file.map { body($0, false) }
        call.url = call.url.map { body($0, true) }
        label = label.map { body($0, false) }
        row = row.map { body($0, false) }
    }
}

extension RealSession {
    /// A session gives its work to the person as a request of theirs: later it runs without the session. nil: kept; otherwise what is wrong.
    func makeRequest(_ call: AgentCall, called name: String, turn: ClaudeTurn) async -> String? {
        let text = (call.request ?? "").trimmingCharacters(in: .whitespacesAndNewlines), values = call.values ?? [:]
        guard (2...60).contains(name.count), foldedWords(text).count > 1, text.count <= 400 else { return "Not kept: give `save_as`, a short name, and `request`, one sentence in the person's language that says what the work does." }
        guard Set(Gaps.names(in: text)) == Set(values.keys) else { return "Not kept: each gap in `request`, such as {client}, needs its value of this time in `values`, and nothing else belongs there." }
        guard isTaken?(name, text) != true else { return "Not kept: the person has a request with that name or those words already. Take another name, or ask them to delete the old one in Pirx." }
        guard turn.isRecording else { return "Not kept: some of this cannot be done again by itself, such as a drag, a click at a place in a picture, a field without a name or a sign-in. Tell the person, and call `done` without `save_as`." }
        let steps = Array(turn.recipeSteps.suffix(call.amount.map { max(1, $0) } ?? Int.max))
        guard (1...Recipes.maxSteps).contains(steps.count) else { return "Not kept: there are \(steps.count) steps, and it takes 1 to \(Recipes.maxSteps). `last` says how many of the last ones are enough." }
        guard let recipe = Recipe(request: text, start: nil, steps: Self.withApps(steps)).opened(for: SavedForm(template: text, values: values)) else {
            return "Not kept: a value of `values` stands in no step as you gave it (or in a script), so the next one would change nothing. Give it exactly as you typed or chose it."
        }
        if guest?.worksAlone != true {
            let input = (try? JSONSerialization.data(withJSONObject: ["nazwa": name, "polecenie": text])).map { String(decoding: $0, as: UTF8.self) } ?? ""
            guard let askConsent, await askConsent(ToolUse(name: "mcp__polecenia__zapisz", input: input)) != .showOnly, !turn.ended else { return "Not kept: the person said no. Call `done` without `save_as`." }
        }
        recipes.keep(recipe)
        requestMade?(name, text)
        return nil
    }

    /// A session can look at any app without opening it. Later somebody else is in front, so the way says which app comes when.
    static func withApps(_ steps: [Recipe.Step]) -> [Recipe.Step] {
        var there: String?, all: [Recipe.Step] = []
        for step in steps {
            if [.open, .script].contains(step.call.tool) { there = step.call.tool == .open ? step.opens : there } else if let app = step.app, app != there {
                if there != "" || all.isEmpty { all.append(.init(call: AgentCall(tool: .open, client: "", app: appName(of: app)), showsNothing: true)) }
                there = app
            }
            all.append(step)
        }
        return all
    }
    private static func appName(of bundleId: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? bundleId
    }
}

extension Recipe.Step {
    /// The app an `open` leads to: "" when that shows only then, as with a page or a file.
    fileprivate var opens: String {
        guard let name = call.app, call.file == nil else { return "" }
        return AppIndex.shared.resolve(name).singleApp?.bundleId ?? ""
    }
}

extension FileSearch {
    /// Where the file is now: at its place, or the only one of that name elsewhere. nil: none, or several, and nobody guesses whose it is.
    static func only(_ path: String) async -> String? {
        let full = (path as NSString).expandingTildeInPath, name = (full as NSString).lastPathComponent
        guard !FileManager.default.fileExists(atPath: full) else { return full }
        let answer = await reply(for: name).text
        // Cut short or not looked through everywhere: there may be another.
        guard !answer.contains("\n[") else { return nil }
        let found = answer.split(separator: "\n").compactMap { line in line.split(separator: " ", maxSplits: 1).last.map { $0.trimmingCharacters(in: .whitespaces) } }
            .filter { $0.hasPrefix("/") && ($0 as NSString).lastPathComponent.caseInsensitiveCompare(name) == .orderedSame }
        return found.count == 1 ? found[0] : nil
    }
}

extension RealSession {
    /// For a session: a request of the person by its name. A known way is done here, step by step through the same questions.
    func doSaved(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        let names = savedNames?() ?? [], said = (call.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let list = names.isEmpty ? "The person has saved no requests yet." : "Saved requests, with what is to be filled in: " + names.joined(separator: "; ") + "."
        guard !said.isEmpty else { return AgentReply(list) }
        if let left = savedMissing?(said), !left.isEmpty { return AgentReply("Not done: say \(left.joined(separator: ", ")) as well, after the name and with commas between.", isError: true) }
        guard let text = savedText?(said), let form = savedForm?(text) else { return AgentReply("There is no such request. " + list, isError: true) }
        guard let recipe = recipes.recipe(for: form.template)?.filled(with: form.values) else {
            return AgentReply("Pirx does not know the steps of it yet. Do it yourself; this is what the person wrote: \(Gaps.fill(form.template, with: form.values))")
        }
        if recipe.steps.first?.call.tool != .open, let start = recipe.start, start != agentMemories.memory(of: call.session).place.flatMap({ place(pid: $0.pid)?.key }) {
            return AgentReply("Not done: it begins in \(start). Go there first with `open`, then ask for it again.", isError: true)
        }
        let recorded = turn.isRecording
        let done = await replay(recipe, turn: turn, settings: settings)
        // The steps are the person's already; the session keeps its own.
        if !recorded { turn.stopRecording() }
        if done == recipe.steps.count { recipes.noteSuccess(of: form.template) } else if turn.wayStop != nil { recipes.noteFailure(of: form.template) }
        guard done < recipe.steps.count else {
            let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
            return AgentReply("Done: all \(done) steps, each checked. Do none of them again, even if the page says nothing about it."
                + (window.isError ? "" : "\nThe window now:\n" + ClaudeTurn.cut(window.text)))
        }
        guard !turn.ended else { return ClaudeTurn.over }
        return AgentReply("\(done) of \(recipe.steps.count) steps are done, and then something was not as before. Go on from there yourself: `look` first. The rest: "
            + recipe.steps[done...].map(\.words).joined(separator: "; ") + ".", isError: true)
    }
}
