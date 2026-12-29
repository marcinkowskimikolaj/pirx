import PirxCore
import Foundation

// ---------------------------------------------------------------------------
// CodexBrain — Codex as the planner, over `codex app-server`
//
// The person's own Codex with their ChatGPT login. Of its own tools, its MCP
// servers and hooks nothing is on: it gets Pirx's tools and no shell.
// ---------------------------------------------------------------------------

public final class CodexBrain: Brain, @unchecked Sendable {
    public let token = UUID().uuidString
    public let socket: URL
    private let executable: URL?
    private let relay: URL
    private let settings: @Sendable () -> BrainSettings
    private let lock = NSLock()
    private var process: LineProcess?
    private var started: BrainSettings?
    private var lastId = 0
    private var openingId = 0
    private var thread: String?
    private var context = 0
    private var lastUsed = Date()

    private final class Turn {
        var prompt: String
        let handler: Handler
        var requestId = 0
        var id: String?
        var reply = ""
        init(_ prompt: String, _ handler: @escaping Handler) { (self.prompt, self.handler) = (prompt, handler) }
    }
    private var turn: Turn?
    /// Interrupted before Codex said what the turn is called.
    private var unwanted: Set<Int> = []
    /// Added by the person and not accepted yet, by the request that carried it.
    private var added: [Int: String] = [:]

    public init(
        executable: URL? = CodexBrain.findCodex(), relay: URL = Bundle.main.executableURL!, socket: URL = AgentSocket.ownURL(),
        settings: @escaping @Sendable () -> BrainSettings = { BrainSettings(model: "") }
    ) {
        (self.executable, self.relay, self.socket, self.settings) = (executable, relay, socket, settings)
    }

    deinit { process?.stop() }

    public static func findCodex() -> URL? {
        findProgram("codex", also: ["/Applications/Codex.app/Contents/Resources/codex", "/Applications/ChatGPT.app/Contents/Resources/codex"])
    }

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    public func warm() { _ = withLock { startIfNeeded() } }

    public var isAsking: Bool { withLock { turn?.id != nil } }

    public func ask(_ prompt: String, handler: @escaping Handler) {
        let problem = withLock { () -> String? in
            if started != settings() { stop() }
            if let problem = startIfNeeded() { return problem }
            if context > BRAIN_CONTEXT_LIMIT || Date().timeIntervalSince(lastUsed) > BRAIN_IDLE_LIMIT { openThread() }
            lastUsed = Date()
            turn = Turn(prompt, handler)
            // Without a thread yet, its opening sends this.
            if thread != nil { sendTurn() } else if openingId == 0 { openThread() }
            return nil
        }
        if let problem { handler(.failed(problem)) }
    }

    public var hasUnread: Bool { withLock { !added.isEmpty } }

    public func steer(_ text: String) -> Bool {
        withLock {
            guard let turn, let id = turn.id, let thread else { return false }
            added[request("turn/steer", [
                "threadId": thread, "expectedTurnId": id, "input": [["type": "text", "text": text]],
            ])] = text
            return true
        }
    }

    public func interrupt() {
        withLock {
            guard let old = turn else { return }
            turn = nil
            added = [:]
            guard let thread, old.requestId > 0 else { return }
            if let id = old.id {
                request("turn/interrupt", ["threadId": thread, "turnId": id])
            } else {
                unwanted.insert(old.requestId)
            }
        }
    }

    public func reset() { withLock { stop() } }

    // MARK: Process (under the lock)

    private static let gone = L("Codex niespodziewanie się zamknął. Spróbuj jeszcze raz.")

    private func stop() {
        process?.stop()
        process = nil
        thread = nil
        openingId = 0
        context = 0
        unwanted = []
        added = [:]
    }

    @discardableResult
    private func request(_ method: String, _ params: [String: Any]) -> Int {
        lastId += 1
        _ = process?.send(["id": lastId, "method": method, "params": params])
        return lastId
    }

    /// The person's own MCP servers: they would only slow the start down.
    static func serverNames(in config: String) -> [String] {
        var names: [String] = []
        for line in config.split(whereSeparator: \.isNewline) {
            guard let match = line.firstMatch(of: /^\s*\[mcp_servers\.([A-Za-z0-9_-]+)[\].]/) else { continue }
            let name = String(match.1)
            if !names.contains(name) { names.append(name) }
        }
        return names
    }

    private func startIfNeeded() -> String? {
        if process?.isRunning == true { return nil }
        stop()
        guard let executable else { return L("Nie znalazłem Codexa na tym Macu. Zainstaluj go i zaloguj się.") }
        func quoted(_ text: String) -> String {
            (try? JSONSerialization.data(withJSONObject: text, options: [.fragmentsAllowed, .withoutEscapingSlashes]))
                .map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
        }
        let config = (try? String(contentsOfFile: NSHomeDirectory() + "/.codex/config.toml", encoding: .utf8)) ?? ""
        var overrides = Self.serverNames(in: config).map { "mcp_servers.\($0).enabled=false" } + [
            "mcp_servers.mac.command=\(quoted(relay.path))",
            "mcp_servers.mac.args=[\"--mcp-own\",\(quoted(socket.path))]",
            "mcp_servers.mac.env_vars=[\"PIRX_OWN\"]", "mcp_servers.mac.default_tools_approval_mode=\"approve\"",
            "mcp_servers.mac.required=true", "mcp_servers.mac.tool_timeout_sec=600", "mcp_servers.mac.supports_parallel_tool_calls=true", "project_doc_max_bytes=0", "analytics.enabled=false",
            "web_search=\"\(settings().searchesWeb ? "live" : "disabled")\"",
        ]
        overrides += [
            "shell_tool", "unified_exec", "apps", "plugins", "multi_agent", "image_generation", "view_image", "hooks", "tool_search",
        ].map { "features.\($0)=false" }
        do {
            process = try LineProcess(
                executable, arguments: ["app-server"] + overrides.flatMap { ["-c", $0] }, token: token
            ) { [weak self] source, message in self?.receive(message, from: source) } ended: { [weak self] in self?.ended($0) }
        } catch { return L("Nie udało się uruchomić Codexa (\(error.localizedDescription)).") }
        started = settings()
        request("initialize", ["clientInfo": ["name": "pirx", "version": "1"]])
        _ = process?.send(["method": "initialized"])
        openThread()
        return nil
    }

    private func openThread() {
        thread = nil
        context = 0
        var params: [String: Any] = [
            "approvalPolicy": "never", "sandbox": "read-only", "ephemeral": true, "baseInstructions": started?.instructions ?? BRAIN_INSTRUCTIONS,
        ]
        if let model = started?.model, !model.isEmpty { params["model"] = model }
        openingId = request("thread/start", params)
    }

    private func sendTurn() {
        guard let turn, let thread else { return }
        var params: [String: Any] = [
            "threadId": thread, "effort": started?.effort ?? "low", "summary": "none",
            "input": [["type": "text", "text": turn.prompt]],
        ]
        if started?.isFast == true { params["serviceTier"] = "priority" }
        turn.requestId = request("turn/start", params)
    }

    private func ended(_ old: LineProcess) {
        let handler = withLock { () -> Handler? in
            guard process === old else { return nil }
            defer { turn = nil }
            stop()
            return turn?.handler
        }
        handler?(.failed(Self.gone))
    }

    // MARK: Events

    private func receive(_ message: [String: Any], from source: LineProcess) {
        let news = withLock { () -> (Handler, BrainEvent)? in
            guard process === source else { return nil }
            let params = message["params"] as? [String: Any] ?? [:]
            guard let method = message["method"] as? String else { return answered(message) }
            if let id = message["id"] {
                // Codex asks for an approval or an input: nobody is there to give one.
                _ = source.send(["id": id, "error": ["code": -32601, "message": "not supported"]])
                return nil
            }
            if method == "thread/tokenUsage/updated" {
                let last = (params["tokenUsage"] as? [String: Any])?["last"] as? [String: Any]
                context = last?["totalTokens"] as? Int ?? context
                // One call of the model; the turn is all of them.
                if let turn, let count = last?["totalTokens"] as? Int { return (turn.handler, .used(BrainUse(tokens: count, cached: last?["cachedInputTokens"] as? Int ?? 0))) }
                return nil
            }
            guard let turn, let id = turn.id,
                id == (params["turnId"] as? String ?? (params["turn"] as? [String: Any])?["id"] as? String)
            else { return nil }
            switch method {
            case "item/started":
                // What was said before a step is not part of the answer.
                turn.reply = ""
                if (params["item"] as? [String: Any])?["type"] as? String == "webSearch" { return (turn.handler, .using(L("Szukam w internecie"))) }
            case "item/agentMessage/delta":
                turn.reply += params["delta"] as? String ?? ""
                return (turn.handler, .text(turn.reply))
            case "item/completed":
                if let item = params["item"] as? [String: Any], item["type"] as? String == "agentMessage" {
                    turn.reply = item["text"] as? String ?? turn.reply
                }
            case "turn/completed":
                let done = params["turn"] as? [String: Any]
                if done?["status"] as? String == "completed", !added.isEmpty {
                    // What the person added came too late for this turn: it gets the next.
                    turn.prompt = added.sorted { $0.key < $1.key }.map(\.value).joined(separator: "\n")
                    (turn.id, turn.reply) = (nil, "")
                    added = [:]
                    sendTurn()
                    return nil
                }
                self.turn = nil
                added = [:]
                lastUsed = Date()
                guard done?["status"] as? String == "completed" else {
                    let said = (done?["error"] as? [String: Any])?["message"] as? String ?? ""
                    return (turn.handler, said.lowercased().contains("limit") ? .ranOut(Self.problem(said)) : .failed(Self.problem(said)))
                }
                return (turn.handler, .done(turn.reply))
            default: break
            }
            return nil
        }
        if let (handler, event) = news { handler(event) }
    }

    private func answered(_ message: [String: Any]) -> (Handler, BrainEvent)? {
        guard let id = message["id"] as? Int else { return nil }
        let result = message["result"] as? [String: Any]
        if added[id] != nil {
            // Refused: the turn is about to end, and that sends it again.
            if message["error"] == nil { added[id] = nil }
            return nil
        }
        if id == openingId {
            thread = (result?["thread"] as? [String: Any])?["id"] as? String
            defer { openingId = 0 }
            if thread != nil {
                sendTurn()
                return nil
            }
        } else if let name = (result?["turn"] as? [String: Any])?["id"] as? String {
            if unwanted.remove(id) != nil, let thread {
                request("turn/interrupt", ["threadId": thread, "turnId": name])
            } else if turn?.requestId == id {
                turn?.id = name
            }
            return nil
        }
        // The thread or the turn could not be started.
        guard let turn, id == openingId || id == turn.requestId || turn.requestId == 0, let error = message["error"] as? [String: Any] else { return nil }
        self.turn = nil
        let said = error["message"] as? String ?? ""
        return (turn.handler, said.lowercased().contains("limit") ? .ranOut(Self.problem(said)) : .failed(Self.problem(said)))
    }

    static func problem(_ text: String) -> String {
        let said = text.lowercased()
        if said.contains("log in") || said.contains("login") || said.contains("unauthorized") || said.contains("401") {
            return L("Codex nie jest zalogowany. Otwórz Terminal, wpisz „codex login” i zaloguj się.")
        }
        if said.contains("limit") { return "Limit Codexa jest wyczerpany. \(text)" }
        return text.isEmpty ? L("Codex nie odpowiedział. Spróbuj jeszcze raz.") : L("Codex zgłosił błąd: \(text)")
    }
}
