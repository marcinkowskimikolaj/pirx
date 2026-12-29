import AppKit
import Carbon
import Foundation
import PirxCore
import os

// ---------------------------------------------------------------------------
// AppScript — many steps inside one app as one AppleScript
//
// Forty cells are one script instead of forty clicks. It stays inside the app
// it is for: nothing that reaches the shell, another app or other code.
// ---------------------------------------------------------------------------

enum AppScript {
    enum Verdict: Equatable {
        /// Only known words that read, or change what the app itself can undo.
        case free
        /// Something else: the person reads it and decides.
        case asks
        case refused(String)
    }

    /// Reaches the shell, files, other apps or other code. Never.
    private static let forbidden: Set<String> = [
        "application", "app", "run", "load", "store", "script", "javascript", "macro", "unix", "evaluate", "execute", "administrator", "current",
        "framework", "scripting", "osascript", "keystroke", "password", "clipboard", "me", "my", "mount", "volume", "handler", "using",
    ]
    /// Everything a script may say without a question: the language itself, and
    /// the plain nouns of documents, tables and files.
    private static let known: Set<String> = Set("""
        set to get return of in if then else end repeat with from times while until exit every first second third last some whose where is are not and or equal \
        equals contains contain begins starts ends does count item items the a an as string integer number real list record boolean true false missing value \
        values result it tell make new at after before beginning properties property name names move exists thru through than greater less div mod length \
        cell cells range row rows column columns table tables sheet sheets document documents window windows file files folder folders front desktop home \
        container formula format width height font bold italic size color alignment vertical date time current day month year start paragraph paragraphs word \
        words character characters text sort sorted by ascending descending header footer index id kind modification creation comment tab tabs slide slides \
        presentation workbook worksheet active used object style title page pages posix alias selection selected target view disk extension displayed reverse \
        formatted merged wrap background data address region content contents interior fill pattern border borders edge weight underline strikethrough \
        center centered left right top bottom middle auto automatic none percent currency decimal duration checkbox rating visible hidden bounds zoom \
        activate linefeed quote space considering ignoring case diacriticals by try error location finder information insertion owner creator size list attribute attributes physical logical path \
        delay modified url version loading message messages mailbox mailboxes inbox account accounts subject sender recipient recipients read status unread note notes event events summary \
        reminder reminders completed due track artist album player state
        """.split(whereSeparator: \.isWhitespace).map(String.init)).subtracting(["current"])
    private static let changes: Set<String> = ["make", "move", "sort"]
    /// Where a change stays on this Mac and ⌘Z or a move back undoes it.
    private static let mayChange: Set<String> = [
        "com.apple.finder", "com.apple.iWork.Numbers", "com.apple.iWork.Pages", "com.apple.iWork.Keynote", "com.apple.TextEdit",
        "com.microsoft.Excel", "com.microsoft.Word", "com.microsoft.Powerpoint",
    ]
    /// What the app itself says it understands, such as "attendee" or "podcast". `nouns` do nothing by themselves;
    /// no word of a command is among them.
    struct Dictionary: Sendable, Equatable {
        /// Commands of the language, of its additions and of every app. A dictionary may use the same word for a thing, or
        /// keep its commands in another file; they ask all the same.
        static let verbs: Set<String> = [
            "copy", "write", "close", "delete", "quit", "save", "saving", "open", "duplicate", "print", "say", "display", "beep", "choose", "run", "launch",
            "reopen", "send", "mount", "log", "restart", "shut", "sleep", "empty", "eject", "erase", "remove", "add", "replace", "replacing", "clear", "paste", "cut",
            "insert", "import", "export", "convert", "execute", "perform", "start", "stop", "play", "pause", "download", "synchronize", "forward", "reply", "redirect",
            "publish", "share", "merge", "undo", "redo", "bounce", "extract", "archive", "accept", "decline", "no", "yes",
        ]
        var nouns: Set<String> = []
        /// Everything it has, also what is called like a command, such as "played": `set` with one of them is a change.
        /// nil: it cannot be read, and then every `set` may be one.
        var names: Set<String>? = []
        static let unreadable: Dictionary = { var none = Dictionary(); none.names = nil; return none }()
        init() {}

        init(xml: Data) {
            guard let document = try? XMLDocument(data: xml, options: [.nodePreserveAll, .documentXInclude]) else { names = nil; return }
            func words(_ path: String) -> Set<String> {
                Set(((try? document.nodes(forXPath: path)) ?? []).compactMap(\.stringValue).flatMap { $0.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) })
            }
            let all = words("//property/@name | //class/@name | //class/@plural | //element/@type")
            names = all.isEmpty ? nil : all
            nouns = words("//class/@name | //class/@plural | //class-extension/property/@name | //class/property/@name | //enumerator/@name | //record-type/property/@name")
                .subtracting(words("//command/@name | //event/@name")).subtracting(Self.verbs)
        }

        private static let read = OSAllocatedUnfairLock(initialState: [String: Dictionary]())
        static func of(_ bundleId: String) -> Dictionary {
            if let known = read.withLock({ $0[bundleId] }) { return known }
            var data: Unmanaged<CFData>?
            guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId),
                OSACopyScriptingDefinitionFromURL(app as CFURL, 0, &data) == noErr, let data else { return .unreadable }
            let found = Dictionary(xml: data.takeRetainedValue() as Data)
            read.withLock { $0[bundleId] = found }
            return found
        }
    }

    /// More than this nobody reads before saying yes.
    static let readable = 900

    static func verdict(_ code: String, bundleId: String, dictionary: @autoclosure () -> Dictionary = Dictionary()) -> Verdict {
        // Quotes and words are found here by plain ASCII, so that nothing looks
        // like one thing to this check and like another to AppleScript.
        var words: [String] = [], word = "", isQuoted = false, isEscaped = false, quoted = "", quotes: [String] = []
        var last: Unicode.Scalar = " "
        for scalar in code.unicodeScalars {
            if isQuoted {
                if isEscaped { isEscaped = false } else if scalar == "\\" { isEscaped = true } else if scalar == "\"" {
                    isQuoted = false
                    quotes.append(quoted)
                    quoted = ""
                    last = " "
                    continue
                }
                quoted.unicodeScalars.append(scalar)
                continue
            }
            guard scalar.isASCII else { return .refused("Outside of quotes use plain English letters and signs only.") }
            guard scalar != "#", scalar != "|", !(scalar == "-" && last == "-"), !(scalar == "*" && last == "("), scalar != "$" else {
                return .refused("Write it without comments and |names|.")
            }
            last = scalar
            if scalar.properties.isAlphabetic || scalar.properties.numericType != nil || scalar == "_" { word.unicodeScalars.append(scalar); continue }
            if !word.isEmpty { words.append(word.lowercased()) }
            word = ""
            if scalar == "\"" { isQuoted = true }
        }
        guard !isQuoted else { return .refused("A quote is not closed.") }
        if !word.isEmpty { words.append(word.lowercased()) }
        for (index, word) in words.enumerated() {
            let next = index + 1 < words.count ? words[index + 1] : ""
            // "read status of message 1" is no reading of a file.
            // The tab in front, and never "current application", which leads out of the app.
            if word == "current", next == "tab" { continue }
            if forbidden.contains(word) || word == "do" || word == "read" && next != "status" || word == "open" && ["location", "for"].contains(next) {
                return .refused("\u{201C}\(word)\u{201D} is not allowed in a script.")
            }
        }
        // Finder walks every folder for it and answers nobody meanwhile, not even after the script is stopped.
        if words.contains("entire") {
            return .refused("\u{201C}entire contents\u{201D} freezes Finder for minutes. Work in one folder: `target of front window`, or `every file of` a folder by name.")
        }
        // The same for a filter over a big folder, such as Downloads: it asks each file.
        if bundleId == "com.apple.finder", words.contains("whose"), !words.contains("window"), !words.contains("windows") {
            return .refused("`whose` over a whole folder freezes Finder. Find the file with the `files` tool, then use its folder and exact name.")
        }
        // "set body to" inside of `tell` changes the app: a property is no name of the script's own, however plain the word.
        let sets = words.contains("set") || words.contains("repeat")
        let app = sets || !words.allSatisfy({ known.contains($0) || $0.allSatisfy(\.isNumber) }) ? dictionary() : Dictionary()
        let nouns = app.nouns
        func isTheirs(_ name: String) -> Bool { known.contains(name) || nouns.contains(name) || app.names?.contains(name) ?? true }
        // Names the script gives itself: "set total to", "repeat with one in".
        var own: Set<String> = []
        for index in words.indices.dropLast(2) {
            if words[index] == "set", words[index + 2] == "to", !nouns.contains(words[index + 1]), !known.contains(words[index + 1]) { own.insert(words[index + 1]) }
            if words[index] == "with", index > 0, words[index - 1] == "repeat" { own.insert(words[index + 1]) }
        }
        let unknown = words.filter { !known.contains($0) && !own.contains($0) && !$0.allSatisfy(\.isNumber) }
        let isPlain = unknown.allSatisfy(nouns.contains)
        let setsSomething = words.indices.dropLast(2).contains {
            words[$0] == "set" && (words[$0 + 2] != "to" || isTheirs(words[$0 + 1]))
                // A loop puts its values into the name after "with".
                || words[$0] == "repeat" && words[$0 + 1] == "with" && isTheirs(words[$0 + 2])
        }
        let isChange = setsSomething || words.contains(where: changes.contains)
        if !isPlain { BrainTrace.note("nieznane słowa skryptu: \(unknown)", since: LiveClock.nowMs()) }
        let toTrash = quotes.contains { ["trash", "kosz", "bin"].contains($0.lowercased()) || $0.lowercased().contains(".trash") }
        // What programs keep for themselves is not brought to where a file can be chosen from.
        let reachesInside = words.contains("library") || quotes.contains { quote in quote.lowercased().split(whereSeparator: { "/:".contains($0) }).contains { $0 == "library" || $0.hasPrefix(".") } }
        let makesAlias = bundleId == "com.apple.finder" && words.contains("make") && zip(words, words.dropFirst()).contains { $0 == "alias" && $1 == "file" }
        return isPlain && !toTrash && !(isChange && reachesInside) && !makesAlias && (!isChange || mayChange.contains(bundleId)) ? .free : .asks
    }

    /// Its result, or what went wrong.
    /// Ends early when `isOver` says so: Stop is for a script, too.
    enum Permission { case given, denied, wouldAsk, unknown }

    /// Whether macOS lets this app script another one, without asking anybody.
    static func permission(for bundleId: String) async -> Permission {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                let target = NSAppleEventDescriptor(bundleIdentifier: bundleId)
                let answer = target.aeDesc.map { AEDeterminePermissionToAutomateTarget($0, typeWildCard, typeWildCard, false) }
                let permission: Permission = switch answer.map(Int.init) {
                case 0: .given
                case errAEEventNotPermitted: .denied
                case -1744: .wouldAsk
                default: .unknown
                }
                done.resume(returning: permission)
            }
        }
    }

    /// Scripts that run now: they must not outlive the app, which would stop them.
    private static let running = OSAllocatedUnfairLock(initialState: [ObjectIdentifier: Process]())
    static func stopAll() { running.withLock { $0.values.forEach { $0.terminate() } } }

    /// After a last line such as `set name of file "a" to "b"` osascript prints what
    /// that was about, and looks for it under the old name: an error after success.
    static func withoutStaleResult(_ code: String) -> String {
        let last = code.split(whereSeparator: \.isNewline).last?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        return ["set name ", "set the name ", "move ", "tell "].contains(where: last.hasPrefix) ? code + "\nreturn \"\"" : code
    }

    static func run(_ code: String, bundleId: String, seconds: Double, isOver: @escaping @Sendable () -> Bool = { false }) async -> AgentReply {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process(), output = Pipe()
                // The limit ends a script that never does, also when Pirx itself is gone by then.
                process.executableURL = URL(fileURLWithPath: "/bin/sh")
                process.arguments = ["-c", "ulimit -t \(Int(seconds) + 5); exec /usr/bin/osascript \"$@\"", "sh", "-e", "tell application id \"\(bundleId)\"\n\(withoutStaleResult(code))\nend tell"]
                process.standardOutput = output
                process.standardError = output
                process.standardInput = FileHandle.nullDevice
                guard (try? process.run()) != nil else { return done.resume(returning: AgentReply("The script could not be started.", isError: true)) }
                running.withLock { $0[ObjectIdentifier(process)] = process }
                defer { running.withLock { $0[ObjectIdentifier(process)] = nil } }
                let deadline = Date().addingTimeInterval(seconds)
                let watch = DispatchSource.makeTimerSource(queue: .global())
                watch.schedule(deadline: .now() + 0.05, repeating: 0.05)
                watch.setEventHandler { if isOver() || Date() > deadline { process.terminate() } }
                watch.resume()
                let said = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                process.waitUntilExit()
                watch.cancel()
                let text = said.count > 8000 ? said.prefix(8000) + "\n[Cut.]" : said
                if process.terminationReason == .uncaughtSignal { return done.resume(returning: AgentReply("The script took too long and was stopped.", isError: true)) }
                done.resume(returning: process.terminationStatus == 0
                    ? AgentReply("Done." + (text.isEmpty ? "" : " Result:\n\(text)")) : AgentReply("The script failed: \(text)", isError: true))
            }
        }
    }
}

extension RealSession {
    /// The app quits: nothing it started goes on without it.
    public func stopHelpers() { AppScript.stopAll() }

    func runScript(_ call: AgentCall, turn: ClaudeTurn, settings: AgentSettings) async -> AgentReply {
        guard let name = call.app, let app = AppIndex.shared.resolve(name).singleApp else {
            return AgentReply("Give the exact name of one app on this Mac.", isError: true)
        }
        guard let code = call.code, !code.isEmpty, code.count <= 8000 else { return AgentReply("Give `code` of up to 8000 characters.", isError: true) }
        guard !isOffLimitsForAgents(name: app.name, bundleId: app.bundleId), !app.bundleId.lowercased().hasSuffix("events"),
            liveSettings.blockedApps[app.bundleId] == nil
        else { return AgentReply("\(app.name) is off limits.", isError: true) }
        let verdict = AppScript.verdict(code, bundleId: app.bundleId, dictionary: .of(app.bundleId))
        if opensBehind, foldedWords(code).contains("activate") { return AgentReply("The app works without coming to the front: leave out `activate`.", isError: true) }
        if case .refused(let why) = verdict { return AgentReply(why, isError: true) }
        // For a script the front window is the person's, when they are in another one of the app.
        let namesFront = !Set(foldedWords(code)).isDisjoint(with: ["front", "frontmost", "active", "current", "first", "1"])
        if namesFront, let work = workWindow, NSRunningApplication(processIdentifier: work.pid)?.bundleIdentifier == app.bundleId, followWindow(pid: work.pid) != nil {
            return AgentReply("Not done: the front window of \(app.name) is the person's now. Work with the controls of yours, or name its window or its address in the script.", isError: true)
        }
        switch await AppScript.permission(for: app.bundleId) {
        case .denied: return AgentReply("macOS does not let Pirx script \(app.name). Work with its controls instead.", isError: true)
        // macOS would ask, and its question stops all other work until the person comes.
        case .unknown where opensBehind && NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleId).isEmpty:
            return AgentReply("\(app.name) is not running. Use `open` first.", isError: true)
        // The person of a session is at the Mac, and a step that waits for them is not lost.
        case .wouldAsk where opensBehind && guest == nil: return AgentReply("Scripts for \(app.name) need the person's yes, who is busy elsewhere. Work with its controls instead.", isError: true)
        default: break
        }
        // As every other step, it waits while the person adds something, and
        // what was meant before that is not done.
        let additions = turn.additions
        while turn.isHeld, !turn.ended { try? await Task.sleep(for: .milliseconds(30)) }
        guard !turn.ended else { return ClaudeTurn.over }
        guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
        let isAllowed = guest?.worksAlone == true || liveSettings.policy == .always || liveSettings.allowedApps[app.bundleId] != nil
        // Who works alone with a shell of its own needs no yes for a script either; what may never be in one is refused above.
        if guest?.worksAlone != true, verdict == .asks || call.risky == true || !isAllowed {
            BrainTrace.note("ZGODA na skrypt: \(code.replacingOccurrences(of: "\n", with: " / "))", since: LiveClock.nowMs())
            guard code.count <= AppScript.readable else {
                return AgentReply("The person has to read this before saying yes: split it into scripts of up to \(AppScript.readable) characters.", isError: true)
            }
            let input = (try? JSONSerialization.data(withJSONObject: ["skrypt": code])).map { String(decoding: $0, as: UTF8.self) } ?? ""
            let use = ToolUse(name: "mcp__\(app.name.replacingOccurrences(of: " ", with: "_"))__skrypt", input: input)
            guard let askConsent, await askConsent(use) != .showOnly, !turn.ended else {
                return AgentReply("The person said no. Do not try it another way.", isError: true)
            }
            guard turn.additions == additions else { return ClaudeTurn.addedMeanwhile }
        }
        let snapshotText = withLoggedText()
        let title = L("Wykonuję skrypt: \(app.name)")
        send(.stepsUpdated(turn.steps + [Step(title: title, status: .current, detail: "brain")]))
        // The first time macOS asks the person whether to allow it.
        let comesForward = foldedWords(code).contains("activate")
        if comesForward { turn.isOpening = true }
        var reply = await AppScript.run(code, bundleId: app.bundleId, seconds: 60) { turn.ended }
        if comesForward { turn.isOpening = false }
        actionLog.record(ActionLogEntry(
            request: snapshotText, action: "Script", target: String(code.prefix(200)), app: app.name, result: reply.isError ? "failed" : "done"
        ))
        turn.steps.append(Step(title: L("Skrypt: \(app.name)"), status: .completed))
        if turn.ended { return ClaudeTurn.over }
        if !reply.isError { noteForRecipe(call, on: nil, turn: turn) }
        let window = await lookAround(AgentCall(tool: .look, client: "", session: call.session), settings: settings)
        if !window.isError {
            let news = turn.news(in: window.text)
            if !news.isEmpty { reply.text += "\n" + news }
        }
        return reply
    }
}
