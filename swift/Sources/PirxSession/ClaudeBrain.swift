import PirxCore
import Foundation

// ---------------------------------------------------------------------------
// ClaudeBrain — Claude Code as the planner, one warm process for many requests
//
// The person's own `claude` runs in the background with their own login and
// nothing but Pirx's tools. A turn goes in as one JSON line, and the reply
// comes back as events. The tools reach the app over a socket of their own
// (`Pirx --mcp-own`), so every step passes the app's checks and questions.
// ---------------------------------------------------------------------------

public final class ClaudeBrain: Brain, @unchecked Sendable {

    /// What the calls of our own relay carry.
    public let token = UUID().uuidString
    private let executable: URL?
    private let relay: URL
    public let socket: URL
    private let settings: @Sendable () -> BrainSettings
    private let lock = NSLock()
    private var process: LineProcess?
    private var started: BrainSettings?
    private var turn: Handler?
    private var prompt = ""
    private var reply = ""
    /// Results of interrupted turns that are still to come.
    private var stale = 0
    /// Added by the person, and not read by the model yet.
    private var unread: [String] = []
    private var addedAt = Date.distantPast
    /// An echo that never comes must not stop everything.
    public var hasUnread: Bool { withLock { !unread.isEmpty && Date().timeIntervalSince(addedAt) < 15 } }
    private var context = 0
    private var lastUsed = Date()

    public init(
        executable: URL? = ClaudeBrain.findClaude(), relay: URL = Bundle.main.executableURL!,
        socket: URL = AgentSocket.ownURL(), settings: @escaping @Sendable () -> BrainSettings = { BrainSettings(model: "sonnet") }
    ) {
        self.executable = executable
        self.relay = relay
        self.socket = socket
        self.settings = settings
    }

    deinit { stop() }

    public static func findClaude() -> URL? { findProgram("claude", also: ["\(NSHomeDirectory())/.claude/local/claude"]) }

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    public var isAsking: Bool { withLock { turn != nil && stale == 0 } }

    /// For this user only, and gone with the process: arguments and the
    /// environment can be read by others, and add-ons inherit the latter.
    private var files: [URL] { ["json", "txt"].map { Self.folder.appendingPathComponent("brain-\(token).\($0)") } }
    private static let folder = copyFolder

    /// What an app that was killed left behind. Only for the one running copy, before it asks anything.
    public static func removeLeftovers(in folder: URL? = nil) {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder ?? Self.folder, includingPropertiesForKeys: nil)) ?? []
        for file in all where file.lastPathComponent.hasPrefix("brain-") && ["json", "txt"].contains(file.pathExtension) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func write(_ data: Data, to file: URL) -> Bool {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        return FileManager.default.createFile(atPath: file.path, contents: data, attributes: [.posixPermissions: 0o600])
    }

    /// Start the process ahead of the first request.
    public func warm() { _ = withLock { startIfNeeded() } }

    /// One turn. `handler` hears `text` any number of times, then `done` or
    /// `failed` once; nothing after `interrupt`.
    public func ask(_ prompt: String, handler: @escaping Handler) {
        let problem = withLock { () -> String? in
            if context > BRAIN_CONTEXT_LIMIT || Date().timeIntervalSince(lastUsed) > BRAIN_IDLE_LIMIT || started != settings() {
                stop()
            }
            if let problem = startIfNeeded() { return problem }
            lastUsed = Date()
            turn = handler
            self.prompt = prompt
            reply = ""
            return process?.send(["type": "user", "message": ["role": "user", "content": prompt]]) == true ? nil : Self.gone
        }
        if let problem {
            withLock { turn = nil }
            handler(.failed(problem))
        }
    }

    /// Claude Code reads it before the model's next step, or as a turn of its own.
    public func steer(_ text: String) -> Bool {
        withLock {
            guard turn != nil, stale == 0,
                process?.send(["type": "user", "message": ["role": "user", "content": text]]) == true
            else { return false }
            unread.append(text)
            addedAt = Date()
            return true
        }
    }

    /// End the running turn; the conversation goes on with the next one.
    public func interrupt() {
        let stopped = withLock { () -> LineProcess? in
            guard turn != nil else { return nil }
            turn = nil
            // Whether an unread message still gets its own answer is not known.
            guard unread.isEmpty else {
                stop()
                return nil
            }
            stale += 1
            _ = process?.send([
                "type": "control_request", "request_id": UUID().uuidString, "request": ["subtype": "interrupt"],
            ])
            return process
        }
        guard let stopped else { return }
        // One that does not listen must not hold up the next request.
        DispatchQueue.global().asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self else { return }
            let waiting = withLock { () -> (String, Handler)? in
                guard process === stopped, stale > 0 else { return nil }
                defer { turn = nil }
                stop()
                return turn.map { (prompt, $0) }
            }
            // Asked meanwhile: a fresh process answers it.
            if let (prompt, handler) = waiting { ask(prompt, handler: handler) }
        }
    }

    /// Forget the conversation.
    public func reset() { withLock { stop() } }

    // MARK: Process (under the lock)

    private static let gone = L("Claude niespodziewanie się zamknął. Spróbuj jeszcze raz.")

    private func stop() {
        process?.stop()
        process = nil
        files.forEach { try? FileManager.default.removeItem(at: $0) }
        stale = 0
        unread = []
        context = 0
    }

    /// Why it cannot run; nil when it does.
    private func startIfNeeded() -> String? {
        if process?.isRunning == true { return nil }
        stop()
        guard let executable else { return L("Nie znalazłem Claude Code na tym Macu. Zainstaluj go i zaloguj się.") }
        let settings = settings(), addOns = settings.addOns
        var all: [String: Any] = [:]
        for server in addOns.active { all[server.key] = server.config }
        all["mac"] = ["command": relay.path, "args": ["--mcp-own", socket.path], "env": ["PIRX_OWN": token]] as [String: Any]
        let servers: [String: Any] = ["mcpServers": all]
        guard let config = try? JSONSerialization.data(withJSONObject: servers, options: [.withoutEscapingSlashes])
        else { return Self.gone }
        guard write(config, to: files[0]), write(Data(settings.instructions.utf8), to: files[1]) else {
            return L("Nie mogę zapisać ustawień Claude w bibliotece użytkownika.")
        }
        started = settings
        let hasAddOns = addOns.usesAccount || !addOns.active.isEmpty
        // Loaded when needed: hundreds of tools would fill the conversation.
        let tools = (settings.searchesWeb ? ["WebSearch"] : []) + (hasAddOns ? ["ToolSearch"] : [])
        // Everything but our own tools goes through `consent`.
        var more = hasAddOns ? ["--permission-prompt-tool", "mcp__mac__consent"] : []
        if !addOns.usesAccount { more.append("--strict-mcp-config") } else if !addOns.refused.isEmpty {
            more += ["--disallowedTools", addOns.refused.joined(separator: ",")]
        }
        do {
            process = try LineProcess(executable, arguments: [
                "-p", "--model", settings.model.isEmpty ? "sonnet" : settings.model, "--effort", settings.effort,
                "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages",
                "--replay-user-messages",
                "--no-session-persistence", "--setting-sources", "",
                "--mcp-config", files[0].path, "--tools", tools.joined(separator: ","),
                "--allowedTools", (["mcp__mac"] + tools).joined(separator: ","),
                "--system-prompt-file", files[1].path,
            ] + more) { [weak self] source, message in self?.receive(message, from: source) } ended: { [weak self] in self?.ended($0) }
        } catch { return L("Nie udało się uruchomić Claude (\(error.localizedDescription)).") }
        return nil
    }

    private func ended(_ old: LineProcess) {
        let handler = withLock { () -> Handler? in
            guard process === old else { return nil }
            defer { turn = nil }
            stop()
            return turn
        }
        handler?(.failed(Self.gone))
    }

    // MARK: Events

    private var use: BrainUse?
    static func failure(_ text: String) -> BrainEvent { text.lowercased().contains("limit") ? .ranOut(problem(text)) : .failed(problem(text)) }

    private func receive(_ message: [String: Any], from source: LineProcess) {
        let news = withLock { () -> (Handler, BrainEvent)? in
            guard process === source else { return nil }
            switch message["type"] as? String {
            case "stream_event":
                guard stale == 0, let turn, let event = message["event"] as? [String: Any] else { return nil }
                switch event["type"] as? String {
                case "content_block_start":
                    // What was said before a step is not part of the answer.
                    reply = ""
                    if let tool = (event["content_block"] as? [String: Any])?["name"] as? String {
                        if tool == "WebSearch" { return (turn, .using(L("Szukam w internecie"))) }
                        if tool.hasPrefix("mcp__"), !tool.hasPrefix("mcp__mac__") {
                            return (turn, .using("Korzystam z: \(ToolUse(name: tool, input: "").addOn)"))
                        }
                    }
                case "content_block_delta":
                    guard let delta = event["delta"] as? [String: Any], let text = delta["text"] as? String else { return nil }
                    reply += text
                    return (turn, .text(reply))
                default: break
                }
                return nil
            case "user":
                // The echo says that the model has it now.
                if message["isReplay"] as? Bool == true, let text = (message["message"] as? [String: Any])?["content"] as? String,
                    let index = unread.firstIndex(of: text) { unread.remove(at: index) }
                return nil
            case "result":
                if let usage = message["usage"] as? [String: Any] {
                    // The last call's prompt is what the next one starts with.
                    let last = (usage["iterations"] as? [[String: Any]])?.last ?? usage
                    context = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]
                        .reduce(0) { $0 + (last[$1] as? Int ?? 0) }
                    let all = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens"].reduce(0) { $0 + (usage[$1] as? Int ?? 0) }
                    if stale == 0 { use = BrainUse(tokens: all, cached: usage["cache_read_input_tokens"] as? Int ?? 0) }
                }
                if stale > 0 {
                    stale -= 1
                    return nil
                }
                guard let turn else { return nil }
                // What the person added came too late for this answer: the next one is about it.
                if !unread.isEmpty, message["is_error"] as? Bool != true {
                    answerAnyway(message["result"] as? String ?? "", after: unread)
                    return nil
                }
                if !unread.isEmpty { stop() }
                self.turn = nil
                lastUsed = Date()
                let text = message["result"] as? String ?? ""
                return (turn, message["is_error"] as? Bool == true ? Self.failure(text) : .done(text))
            default:
                return nil
            }
        }
        guard let (handler, event) = news else { return }
        if let use = withLock({ defer { use = nil }; return use }) { handler(.used(use)) }
        handler(event)
        switch event {
        case .text, .using, .used: break
        case .done, .failed, .ranOut: renewLater()
        }
    }

    /// The next answer is about what was added. When none comes, this one stands.
    private func answerAnyway(_ text: String, after added: [String]) {
        let before = prompt
        DispatchQueue.global().asyncAfter(deadline: .now() + 8) { [weak self] in
            let handler = self?.withLock { () -> Handler? in
                guard let self, self.unread == added, self.prompt == before, let turn = self.turn else { return nil }
                (self.turn, self.unread) = (nil, [])
                return turn
            }
            handler?(.done(text))
        }
    }

    /// Start the next conversation while nobody waits for it.
    private func renewLater() {
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + BRAIN_IDLE_LIMIT + 1) { [weak self] in
            self?.withLock {
                guard let self, self.turn == nil, self.context > 0, Date().timeIntervalSince(self.lastUsed) > BRAIN_IDLE_LIMIT else { return }
                self.stop()
                _ = self.startIfNeeded()
            }
        }
    }

    /// An error of Claude Code in the person's language.
    static func problem(_ text: String) -> String {
        let said = text.lowercased()
        if said.contains("login") || said.contains("authenticat") || said.contains("oauth") {
            return L("Claude nie jest zalogowany. Otwórz Terminal, wpisz „claude” i zaloguj się.")
        }
        if said.contains("limit") { return L("Limit Claude jest wyczerpany. \(text)") }
        return text.isEmpty ? L("Claude nie odpowiedział. Spróbuj jeszcze raz.") : L("Claude zgłosił błąd: \(text)")
    }
}
