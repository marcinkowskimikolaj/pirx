import Foundation
import Security

// ---------------------------------------------------------------------------
// ApiBrain — any model with an OpenAI-compatible address as the planner
//
// Ollama and LM Studio on this Mac, or a provider the person has a key for.
// The model gets the same tools as Claude and Codex, through the same relay,
// so every step passes the same checks and questions.
// ---------------------------------------------------------------------------

public final class ApiBrain: Brain, @unchecked Sendable {
    /// Where the model is. The key is read from the keychain when it is needed.
    public struct Place: Equatable, Sendable {
        public var address: String
        public var key: String
        public init(address: String, key: String = "") { (self.address, self.key) = (address, key) }

        /// Only over an encrypted connection, or on this Mac.
        public var url: URL? {
            let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let parts = URLComponents(string: text), let host = parts.host, !host.isEmpty, parts.user == nil else { return nil }
            guard parts.scheme == "https" || parts.scheme == "http" && Self.isLocal(host) else { return nil }
            let base = text.hasSuffix("/") ? String(text.dropLast()) : text
            return URL(string: base.hasSuffix("/chat/completions") ? base : base + "/chat/completions")
        }
        public static func isLocal(_ host: String) -> Bool { ["localhost", "127.0.0.1", "[::1]", "::1"].contains(host) }
    }

    /// A model that never ends its turn is stopped here.
    static let maxRounds = 60

    public let token = UUID().uuidString
    public let socket: URL
    private let place: @Sendable () -> Place
    private let settings: @Sendable () -> BrainSettings
    private let session: URLSession
    private let lock = NSLock()
    /// The conversation so far: only whole exchanges, so that it can always go on.
    private var history: [[String: Any]] = []
    private var tokens = 0
    private var lastUsed = Date()
    private var began: BrainSettings?
    private var asked: URL?
    private var task: Task<Void, Never>?
    private var turn = 0
    private var added: [String] = []
    private var calls: ToolCalls?
    /// The model refused pictures: from then on it is told so.
    private var isBlind = false

    public init(
        socket: URL = AgentSocket.ownURL(), session: URLSession = .init(configuration: .ephemeral),
        place: @escaping @Sendable () -> Place, settings: @escaping @Sendable () -> BrainSettings
    ) {
        (self.socket, self.session, self.place, self.settings) = (socket, session, place, settings)
    }

    deinit { task?.cancel() }

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    /// Nothing to start: the server keeps the model warm, or does not.
    public func warm() {}
    public var isAsking: Bool { withLock { task != nil } }
    public var hasUnread: Bool { withLock { !added.isEmpty } }

    public func steer(_ text: String) -> Bool {
        withLock {
            guard task != nil else { return false }
            added.append(text)
            return true
        }
    }

    public func interrupt() {
        let old = withLock { () -> (Task<Void, Never>?, ToolCalls?) in
            defer { (task, calls, added) = (nil, nil, []) }
            turn += 1
            return (task, calls)
        }
        old.0?.cancel()
        old.1?.stop()
    }

    public func reset() {
        interrupt()
        withLock { (history, tokens) = ([], 0) }
    }

    public func ask(_ prompt: String, handler: @escaping Handler) {
        let place = place(), settings = settings()
        guard let url = place.url else { return handler(.failed("Adres modelu musi zaczynać się od https:// albo wskazywać na ten Mac (http://localhost).")) }
        guard !settings.model.isEmpty else { return handler(.failed("Wpisz nazwę modelu w Ustawieniach, w części Mózg.")) }
        let calls = ToolCalls(socket: socket, token: token)
        withLock {
            if began != settings || asked != url || tokens > BRAIN_CONTEXT_LIMIT || Date().timeIntervalSince(lastUsed) > BRAIN_IDLE_LIMIT { (history, tokens) = ([], 0) }
            // Another model may well take pictures.
            if began != settings || asked != url { isBlind = false }
            (began, asked, lastUsed, self.calls, added) = (settings, url, Date(), calls, [])
            turn += 1
            let mine = turn
            task = Task { [weak self] in
                let result = await self?.work(prompt, url: url, key: place.key, settings: settings, calls: calls, turn: mine, handler: handler)
                guard let self, let result, end(mine) else { return }
                handler(result)
            }
        }
    }

    /// False when another turn has begun: this one says nothing more.
    private func end(_ mine: Int) -> Bool {
        withLock {
            guard turn == mine, task != nil else { return false }
            (task, calls, lastUsed) = (nil, nil, Date())
            return true
        }
    }

    // MARK: A turn

    private func work(
        _ prompt: String, url: URL, key: String, settings: BrainSettings, calls: ToolCalls, turn mine: Int, handler: @escaping Handler
    ) async -> BrainEvent {
        var talk = withLock { history } + [["role": "user", "content": prompt]]
        let system: [String: Any] = ["role": "system", "content": settings.instructions]
        for _ in 0..<Self.maxRounds {
            let answer: Answer
            do {
                answer = try await complete([system] + talk, url: url, key: key, model: settings.model) { text in
                    if self.withLock({ self.turn == mine }) { handler(.text(text)) }
                }
            } catch let problem as Problem {
                // Some models take no pictures: say so instead, and go on.
                if problem.status == 400 || problem.status == 404 || problem.status == 422, Self.dropPictures(&talk) {
                    withLock { isBlind = true }
                    continue
                }
                return .failed(problem.words)
            } catch { return .failed(Self.words(for: error, isLocal: Place.isLocal(url.host ?? ""))) }
            guard !Task.isCancelled else { return .done("") }
            talk.append(answer.message)
            if answer.calls.isEmpty {
                let more = withLock { () -> [String] in
                    defer { added = [] }
                    if added.isEmpty { (history, tokens) = (Self.withoutPictures(talk), answer.tokens) }
                    return added
                }
                // What the person added came too late for this answer: it gets the next.
                if more.isEmpty { return .done(answer.text) }
                talk.append(["role": "user", "content": more.joined(separator: "\n")])
                continue
            }
            var pictures: [[String: Any]] = []
            for call in answer.calls {
                let reply = await calls.run(call.name, call.arguments)
                guard !Task.isCancelled else { return .done("") }
                talk.append(["role": "tool", "tool_call_id": call.id, "content": reply.text])
                if let picture = reply.picture { pictures.append(["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(picture)"]]) }
            }
            if !pictures.isEmpty {
                talk.append(["role": "user", "content": withLock { isBlind } ? Self.noPictures : [["type": "text", "text": "Zrzut, o który prosisz."]] + pictures] as [String: Any])
            }
            let more = withLock { () -> [String] in
                defer { added = [] }
                return added
            }
            if !more.isEmpty { talk.append(["role": "user", "content": more.joined(separator: "\n")]) }
        }
        return .failed("Model zrobił \(Self.maxRounds) kroków i nie skończył, więc go zatrzymałem.")
    }

    private static let noPictures = "Ten model nie ogląda obrazów. Radź sobie narzędziem look."

    private static func dropPictures(_ talk: inout [[String: Any]]) -> Bool {
        let hadAny = talk.contains { $0["content"] is [[String: Any]] }
        talk = talk.map { $0["content"] is [[String: Any]] ? $0.merging(["content": noPictures]) { $1 } : $0 }
        return hadAny
    }
    /// A picture is of use once, and dear in every later request.
    private static func withoutPictures(_ talk: [[String: Any]]) -> [[String: Any]] {
        talk.map { $0["content"] is [[String: Any]] ? $0.merging(["content": "(Zrzut ekranu.)"]) { $1 } : $0 }
    }

    // MARK: The request

    struct Problem: Error { var status: Int, words: String }
    struct Call: Equatable { var id: String, name: String, arguments: String }
    struct Answer {
        var text = "", calls: [Call] = [], tokens = 0
        var message: [String: Any] {
            var message: [String: Any] = ["role": "assistant", "content": text]
            if !calls.isEmpty {
                message["tool_calls"] = calls.map { ["id": $0.id, "type": "function", "function": ["name": $0.name, "arguments": $0.arguments]] as [String: Any] }
            }
            return message
        }

        /// One `data:` line of the stream. Calls come in pieces, by their index.
        mutating func add(_ event: [String: Any]) {
            tokens = (event["usage"] as? [String: Any])?["total_tokens"] as? Int ?? tokens
            guard let delta = (event["choices"] as? [[String: Any]])?.first?["delta"] as? [String: Any] else { return }
            text += delta["content"] as? String ?? ""
            for part in delta["tool_calls"] as? [[String: Any]] ?? [] {
                let function = part["function"] as? [String: Any] ?? [:]
                // Ollama sends whole calls without a useful index: a new id is a new call.
                let id = part["id"] as? String ?? "", isNew = !id.isEmpty && !calls.contains { $0.id == id }
                let index = isNew || calls.isEmpty ? calls.count : min(part["index"] as? Int ?? calls.count - 1, calls.count - 1)
                if index == calls.count { calls.append(Call(id: id.isEmpty ? "call_\(index)" : id, name: "", arguments: "")) }
                calls[index].name += function["name"] as? String ?? ""
                calls[index].arguments += function["arguments"] as? String ?? ""
            }
        }
    }

    /// Ours, as this kind of address takes them. `consent` is not for the model.
    nonisolated(unsafe) static let tools: [[String: Any]] = AgentRelay.ownTools.filter { $0["name"] as? String != "consent" }.map { tool in
        ["type": "function", "function": ["name": tool["name"]!, "description": tool["description"]!, "parameters": tool["inputSchema"]!] as [String: Any]]
    }

    private func complete(_ messages: [[String: Any]], url: URL, key: String, model: String, said: (String) -> Void) async throws -> Answer {
        var request = URLRequest(url: url, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model, "messages": messages, "tools": Self.tools, "stream": true, "stream_options": ["include_usage": true],
        ], options: [.sortedKeys, .withoutEscapingSlashes])
        // A redirect could carry the key and the screen somewhere else.
        let (bytes, response) = try await session.bytes(for: request, delegate: NoRedirects())
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            var body = ""
            for try await line in bytes.lines where body.count < 2000 { body += line }
            throw Problem(status: status, words: Self.words(status: status, body: body))
        }
        var answer = Answer()
        for try await line in bytes.lines {
            guard line.hasPrefix("data:") else { continue }
            let data = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if data == "[DONE]" { break }
            guard let event = (try? JSONSerialization.jsonObject(with: Data(data.utf8))) as? [String: Any] else { continue }
            if let error = event["error"] as? [String: Any] { throw Problem(status: 0, words: Self.words(status: 0, body: error["message"] as? String ?? "")) }
            let before = answer.text
            answer.add(event)
            if answer.text != before, answer.calls.isEmpty { said(answer.text) }
        }
        return answer
    }

    static func words(status: Int, body: String) -> String {
        let said = ((try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any]).flatMap { body in
            (body["error"] as? [String: Any])?["message"] as? String ?? body["error"] as? String
        } ?? body
        let detail = said.isEmpty ? "" : " \(said.prefix(200))"
        return switch status {
        case 401, 403: "Klucz do modelu jest zły albo go brakuje. Popraw go w Ustawieniach, w części Mózg."
        case 402: "Na koncie u dostawcy modelu skończyły się środki."
        case 404: "Pod tym adresem nie ma takiego modelu.\(detail)"
        case 429: "Dostawca modelu ogranicza teraz liczbę pytań. Spróbuj za chwilę."
        case 500...: "Serwer modelu ma awarię (\(status)). Spróbuj za chwilę."
        default: "Model zgłosił błąd.\(detail)"
        }
    }

    static func words(for error: any Error, isLocal: Bool) -> String {
        switch (error as? URLError)?.code {
        case .cannotConnectToHost?, .networkConnectionLost?:
            isLocal ? "Model na tym Macu nie odpowiada. Uruchom Ollamę albo LM Studio." : "Nie mogę połączyć się z serwerem modelu."
        case .notConnectedToInternet?, .cannotFindHost?, .dnsLookupFailed?: "Nie ma połączenia z serwerem modelu. Sprawdź internet i adres."
        case .timedOut?: "Model nie odpowiedział w dwie minuty."
        default: "Nie udało się zapytać modelu (\(error.localizedDescription))."
        }
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) { completionHandler(nil) }
}

/// Our tools, called through the same relay the other brains start as a program.
final class ToolCalls: @unchecked Sendable {
    struct Reply { var text: String; var picture: String? }
    private let lock = NSLock()
    private var waiting: [Int: CheckedContinuation<Reply, Never>] = [:]
    private var last = 0
    private var isOver = false
    private var relay: AgentRelay?

    init(socket: URL, token: String) {
        relay = AgentRelay(url: socket, session: token, isOwn: true) { [weak self] data in self?.receive(data) }
    }

    func run(_ name: String, _ arguments: String) async -> Reply {
        // An empty text is what some models send for a tool without arguments.
        let given = arguments.trimmingCharacters(in: .whitespaces).isEmpty ? [:] : (try? JSONSerialization.jsonObject(with: Data(arguments.utf8))) as? [String: Any]
        guard let given else { return Reply(text: "The arguments are not valid JSON. Call it again.") }
        return await withCheckedContinuation { continuation in
            lock.lock()
            guard !isOver else {
                lock.unlock()
                return continuation.resume(returning: Reply(text: "Stopped."))
            }
            last += 1
            let id = last, relay = relay
            waiting[id] = continuation
            lock.unlock()
            let message: [String: Any] = ["jsonrpc": "2.0", "id": id, "method": "tools/call", "params": ["name": name, "arguments": given]]
            guard let data = try? JSONSerialization.data(withJSONObject: message) else { return answer(id, Reply(text: "Not a valid call.")) }
            relay?.receive(String(decoding: data, as: UTF8.self))
        }
    }

    private func receive(_ data: Data) {
        guard let message = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let id = message["id"] as? Int else { return }
        let content = (message["result"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
        let problem = (message["error"] as? [String: Any])?["message"] as? String
        answer(id, Reply(text: problem ?? content.compactMap { $0["text"] as? String }.joined(separator: "\n"), picture: content.compactMap { $0["data"] as? String }.first))
    }

    private func answer(_ id: Int, _ reply: Reply) {
        lock.lock()
        let continuation = waiting.removeValue(forKey: id)
        lock.unlock()
        continuation?.resume(returning: reply)
    }

    func stop() {
        lock.lock()
        let left = Array(waiting.values), relay = relay
        (waiting, isOver, self.relay) = ([:], true, nil)
        lock.unlock()
        relay?.stopAll()
        left.forEach { $0.resume(returning: Reply(text: "Stopped.")) }
    }
}

/// The key to a provider, in the keychain of this user on this Mac.
public enum ModelKey {
    public static func read() -> String { KeyBox.own.item("model.klucz").map { String(decoding: $0, as: UTF8.self) } ?? "" }

    /// Empty takes it away.
    @discardableResult
    public static func save(_ key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return KeyBox.own.put("model.klucz", key.isEmpty ? nil : Data(key.utf8))
    }
}
