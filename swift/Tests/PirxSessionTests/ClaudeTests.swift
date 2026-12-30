import Foundation
import Testing
import PirxCore
@testable import PirxSession

/// Does what the request says, line by line: `klik X`, `wpisz X`, `czekaj`,
/// `sluchaj` (until the person adds something), `wolno`, or text to reply with. Each program's protocol comes after it.
private let fakeHands = #"""
#!/usr/bin/python3
import json, os, re, socket, sys, threading
token = os.environ.get("PIRX_OWN")
stopped, added, late, listens = threading.Event(), threading.Event(), [], [False]
def more(text):
    """Takes what the person adds; False when the running turn does not listen."""
    late.append(text)
    if listens[0]: added.set()
    return listens[0]
def out(o): print(json.dumps(o), flush=True)
def call(**fields):
    s = socket.socket(socket.AF_UNIX); s.connect(path)
    s.sendall((json.dumps({"client": "x", "session": token, **fields}) + "\n").encode())
    data = b""
    while not data.endswith(b"\n"):
        more = s.recv(65536)
        if not more: break
        data += more
    return json.loads(data)
def work(text):
    if "Polecenie użytkownika: " not in text: return "potem: " + text
    request = text.split("Polecenie użytkownika: ")[1].split("\n\n<okno")[0]
    screen, said = text, []
    for part in request.split("; "):
        word, _, rest = part.partition(" ")
        if word in ("klik", "wpisz"):
            name = rest if word == "klik" else rest.split("=")[0]
            found = re.search(r"\[(e\d+)\][^“\n]*“" + re.escape(name) + "”", screen)
            fields = {"tool": "click", "id": found[1]} if word == "klik" else {"tool": "type", "id": found[1], "text": rest.split("=")[1]}
            reply = call(**fields)
            said.append(("BŁĄD " if reply["isError"] else "OK ") + reply["text"].split("\n")[0])
        elif word == "czekaj":
            listens[0] = True; stopped.wait(20); listens[0] = False; return None
        elif word == "sluchaj":
            listens[0] = True
            if not added.wait(5): said.append("BŁĄD cisza")
            listens[0] = False; added.clear(); said.append(late.pop())
        elif word == "wolno": stopped.wait(0.6)
        else: said.append(part)
    return None if stopped.is_set() else " | ".join(said)

"""#

/// Claude Code's protocol.
private let fakeClaude = fakeHands + #"""
config = json.load(open(sys.argv[sys.argv.index("--mcp-config") + 1]))
token = config["mcpServers"]["mac"]["env"]["PIRX_OWN"]
path = config["mcpServers"]["mac"]["args"][1]
def turn(text):
    answer = work(text)
    if answer is None: return
    out({"type": "stream_event", "event": {"type": "content_block_start", "content_block": {"type": "text"}}})
    out({"type": "stream_event", "event": {"type": "content_block_delta", "delta": {"type": "text_delta", "text": answer}}})
    out({"type": "result", "is_error": False, "result": answer, "usage": {"input_tokens": 5}})
    if late:
        text = late.pop()
        out({"type": "user", "isReplay": True, "message": {"role": "user", "content": text}})
        turn(text)
for line in sys.stdin:
    message = json.loads(line)
    if message["type"] == "control_request":
        stopped.set(); out({"type": "result", "is_error": True, "subtype": "error_during_execution"})
    elif "Polecenie użytkownika: " not in message["message"]["content"]:
        if more(message["message"]["content"]): out({"type": "user", "isReplay": True, "message": message["message"]})
    else:
        late.clear(); stopped.clear(); threading.Thread(target=turn, args=(message["message"]["content"],), daemon=True).start()
"""#

/// The app server of Codex.
private let fakeCodex = fakeHands + #"""
path = json.loads(next(a for a in sys.argv if a.startswith("mcp_servers.mac.args=")).split("=", 1)[1])[1]
def turn(text, name):
    ids = {"threadId": "t", "turnId": name}
    answer = work(text)
    if answer is None: return
    out({"method": "item/started", "params": {"item": {"type": "agentMessage"}, **ids}})
    out({"method": "item/agentMessage/delta", "params": {"delta": answer, **ids}})
    out({"method": "item/completed", "params": {"item": {"type": "agentMessage", "text": answer}, **ids}})
    out({"method": "turn/completed", "params": {"threadId": "t", "turn": {"id": name, "status": "completed"}}})
for line in sys.stdin:
    message = json.loads(line); method, number = message.get("method"), message.get("id")
    if method == "initialize": out({"id": number, "result": {}})
    elif method == "thread/start": out({"id": number, "result": {"thread": {"id": "t"}}})
    elif method == "turn/start":
        stopped.clear(); name = f"u{number}"
        out({"id": number, "result": {"turn": {"id": name}}})
        out({"id": 900, "method": "item/tool/requestUserInput", "params": {}})
        threading.Thread(target=turn, args=(message["params"]["input"][0]["text"], name), daemon=True).start()
    elif method == "turn/steer":
        if more(message["params"]["input"][0]["text"]): out({"id": number, "result": {"turnId": message["params"]["expectedTurnId"]}})
        else: late.clear(); out({"id": number, "error": {"message": "no active turn to steer"}})
    elif method == "turn/interrupt":
        stopped.set(); out({"id": number, "result": {}})
        out({"method": "turn/completed", "params": {"threadId": "t", "turn": {"id": message["params"]["turnId"], "status": "interrupted"}}})
"""#

/// A server with an OpenAI-compatible address. It remembers nothing: what it
/// does next follows from the conversation it is sent, as with a real one.
private let fakeModel = #"""
#!/usr/bin/python3
import json, re, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
class Model(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        talk = body["messages"]
        if self.headers.get("Authorization") != "Bearer sekret" or talk[0]["role"] != "system" or not body["tools"]:
            self.send_response(401); self.end_headers(); return
        start = max(i for i, m in enumerate(talk) if m["role"] == "user" and "Polecenie użytkownika: " in m["content"])
        prompt, after = talk[start]["content"], talk[start + 1:]
        results = [m["content"] for m in after if m["role"] == "tool"]
        added = [m["content"] for m in after if m["role"] == "user"]
        self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.end_headers()
        said, screen = [], prompt
        for part in prompt.split("Polecenie użytkownika: ")[1].split("\n\n<okno")[0].split("; "):
            word, _, rest = part.partition(" ")
            if word in ("klik", "wpisz"):
                if not results:
                    name = rest if word == "klik" else rest.split("=")[0]
                    found = re.search(r"\[(e\d+)\][^“\n]*“" + re.escape(name) + "”", screen)[1]
                    return self.call("click" if word == "klik" else "type", {"id": found} if word == "klik" else {"id": found, "text": rest.split("=")[1]}, len(after))
                text = results.pop(0)
                said.append(("OK " if "ot done" not in text and "assword" not in text and "is a button" not in text else "BŁĄD ") + text.split("\n")[0])
            elif word == "czekaj": time.sleep(20); return
            elif word == "sluchaj":
                if not results: time.sleep(1); return self.call("look", {}, len(after))
                results.pop(0); said.append(added.pop(0) if added else "BŁĄD cisza")
            elif word == "wolno":
                if not added: time.sleep(0.6)
            else: said.append(part)
        self.say("potem: " + added[-1] if added else " | ".join(said))
    def event(self, delta):
        self.wfile.write(b"data: " + json.dumps({"choices": [{"index": 0, "delta": delta}]}).encode() + b"\n\n"); self.wfile.flush()
    def end(self):
        self.wfile.write(b'data: {"choices": [], "usage": {"total_tokens": 50}}\n\ndata: [DONE]\n\n')
    def say(self, text):
        for piece in (text[:3], text[3:]): self.event({"content": piece})
        self.end()
    def call(self, name, arguments, number):
        # In pieces, as real servers send it.
        text = json.dumps(arguments)
        self.event({"tool_calls": [{"index": 0, "id": f"c{number}", "function": {"name": name, "arguments": ""}}]})
        for piece in (text[:5], text[5:]): self.event({"tool_calls": [{"index": 0, "function": {"arguments": piece}}]})
        self.end()
server = ThreadingHTTPServer(("127.0.0.1", 0), Model)
print(server.server_port, flush=True)
server.serve_forever()
"""#

enum Kind: String, CaseIterable, Sendable { case claude, codex, api }

@Suite struct ClaudeTests {
    private final class Setup {
        let harness: LiveHarness
        let brain: any Brain
        let folder: URL
        private var server: Process?

        init(_ kind: Kind = .claude, policy: ActingPolicy = .always) throws {
            let tree = PirxCore.repoRoot().appendingPathComponent("tests/fixtures/pl_fixture_tree.txt")
            harness = LiveHarness(tree: tree, elements: try parseTreeFile(tree), appName: "Poczta")
            folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("sf-\(UUID().uuidString.prefix(8))")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let script = folder.appendingPathComponent("claude")
            try [.claude: fakeClaude, .codex: fakeCodex, .api: fakeModel][kind]!.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
            let socket = folder.appendingPathComponent("s")
            switch kind {
            case .claude: brain = ClaudeBrain(executable: script, relay: script, socket: socket)
            case .codex: brain = CodexBrain(executable: script, relay: script, socket: socket)
            case .api:
                let server = Process(), pipe = Pipe()
                (server.executableURL, server.standardOutput) = (script, pipe)
                try server.run()
                let port = String(decoding: pipe.fileHandleForReading.availableData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                self.server = server
                brain = ApiBrain(socket: socket, place: { .init(address: "http://127.0.0.1:\(port)/v1/", key: "sekret") }, settings: { BrainSettings(model: "udawany") })
            }
            harness.session.setActingPolicy(policy)
            harness.driver.use(brain)
        }

        deinit {
            brain.reset()
            server?.terminate()
            try? FileManager.default.removeItem(at: folder)
        }

        /// The final answer to `request`.
        func answer(_ request: String) async throws -> String {
            harness.driver.submitRequest(request)
            return try await finished()
        }

        func finished() async throws -> String {
            try await harness.collector.waitUntil { $0.lastResponse() != nil }
            return harness.session.snapshot.proposedAction?.text ?? ""
        }

        func wait(_ what: @escaping (SessionEvent) -> Bool) async throws {
            try await harness.collector.waitUntil { $0.contains(where: what) }
        }

        func confirm() {
            harness.driver.reportConfirmingClick(TapEvent(type: .leftMouseDown))
        }
    }

    private static func isConfirm(_ event: SessionEvent) -> Bool {
        if case .confirmRequest = event { true } else { false }
    }

    @Test("A question is answered and nothing is clicked", arguments: Kind.allCases)
    func answers(kind: Kind) async throws {
        let setup = try Setup(kind)
        #expect(try await setup.answer("Jest jedna wiadomość.") == "Jest jedna wiadomość.")
        #expect(setup.harness.session.snapshot.response == .completed)
        #expect(!setup.harness.postedAnything())
    }

    @Test("Several steps are done in one request, and listed in Polish", arguments: Kind.allCases)
    func steps(kind: Kind) async throws {
        let setup = try Setup(kind)
        let answer = try await setup.answer("klik Załącz plik; wpisz Temat=Żółć; gotowe")
        #expect(answer.hasPrefix("OK ") && answer.hasSuffix("gotowe") && !answer.contains("BŁĄD"), "\(answer)")
        #expect(setup.harness.session.snapshot.steps.map(\.title) == ["Kliknij „Załącz plik”", "Wpisz „Żółć”"])
        #expect(setup.harness.postedAnything())
    }

    @Test("A saved request is done again without the model, with every question, and given back to it when the window differs")
    func recipes() async throws {
        let setup = try Setup(), driver = setup.harness.driver
        let file = setup.folder.appendingPathComponent("przepisy.json")
        driver.recipes = Recipes(file: file)
        driver.isSaved = { _ in true }
        // The model says on a line of its own that the same steps will do next time.
        let request = "klik Załącz plik; wpisz Temat=Raport; \nPOWTARZALNE"
        #expect(try await setup.answer(request).contains("POWTARZALNE") == false)
        let recipe = try #require(driver.recipes.recipe(for: request))
        #expect(recipe.steps.map(\.label) == ["Załącz plik", "Temat"] && recipe.steps[1].call.text == "Raport")

        // Were the model asked, its answer would begin with OK.
        setup.harness.collector.clear()
        #expect(try await setup.answer(request) == "Gotowe.")
        #expect(setup.harness.session.snapshot.steps.map(\.title) == ["Kliknij „Załącz plik”", "Wpisz „Raport”"])

        // Sending is asked about here, too.
        var send = AgentCall(tool: .click, client: "")
        send.risky = true
        driver.recipes.keep(Recipe(request: request, start: nil, steps: [.init(call: send, role: "AXButton", label: "Wyślij")]))
        setup.harness.collector.clear()
        driver.submitRequest(request)
        try await setup.wait(Self.isConfirm)
        setup.harness.session.cancelCurrentRequest()
        try await setup.wait { if case .responseDone = $0 { true } else { false } }

        driver.recipes.keep(Recipe(request: request, start: nil, steps: [recipe.steps[0], .init(call: send, role: "AXButton", label: "Nie ma mnie")]))
        setup.harness.collector.clear()
        #expect(try await setup.answer(request).hasPrefix("OK "))
        // The model did the first step once more, so what it did is no way to keep; the old one has one failure.
        #expect(driver.recipes.recipe(for: request)?.failures == 1 && driver.recipes.recipe(for: request)?.steps.count == 2)
    }

    @Test("A way is mended by new steps, not by one done twice")
    func mending() {
        func step(_ label: String) -> Recipe.Step { .init(call: AgentCall(tool: .click, client: ""), role: "AXButton", label: label) }
        #expect(Recipes.mends([step("Nowa"), step("Zapisz szkic")], from: 1))
        #expect(Recipes.mends([step("Dalej"), step("Dalej")], from: 0))
        #expect(!Recipes.mends([step("Nowa")], from: 1))
        #expect(!Recipes.mends([step("Nowa"), step("Nowa"), step("Zapisz szkic")], from: 1))
    }

    @Test("One slip keeps the way, two throw it away, and what the person has shown stays")
    func slips() {
        let recipes = Recipes(file: FileManager.default.temporaryDirectory.appendingPathComponent("przepisy-\(UUID().uuidString).json"))
        var way = Recipe(request: "Faktura", start: nil, steps: [.init(call: AgentCall(tool: .click, client: ""), role: "AXButton", label: "Nowa")])
        recipes.keep(way)
        recipes.noteFailure(of: "Faktura")
        #expect(recipes.recipe(for: "Faktura")?.failures == 1)
        recipes.noteSuccess(of: "Faktura")
        recipes.noteFailure(of: "Faktura")
        #expect(recipes.recipe(for: "Faktura")?.failures == 1)
        recipes.noteFailure(of: "Faktura")
        #expect(recipes.recipe(for: "Faktura") == nil)
        way.isShown = true
        recipes.keep(way)
        for _ in 0..<3 { recipes.noteFailure(of: "Faktura") }
        #expect(recipes.recipe(for: "Faktura")?.failures == 3)
    }

    @Test("What the person adds while a saved way is replayed goes to the model, and the way is kept")
    func addingToAReplay() async throws {
        let setup = try Setup(), driver = setup.harness.driver
        driver.recipes = Recipes(file: setup.folder.appendingPathComponent("przepisy.json"))
        driver.isSaved = { _ in true }
        var click = AgentCall(tool: .click, client: "")
        click.risky = true
        // The question holds the replay for as long as this needs.
        let request = "gotowe"
        driver.recipes.keep(Recipe(request: request, start: nil, steps: [.init(call: click, role: "AXButton", label: "Wyślij")]))
        driver.submitRequest(request)
        try await setup.wait(Self.isConfirm)
        #expect(driver.steer("jednak nie wysyłaj"))
        setup.confirm()
        #expect(setup.harness.session.confirmPendingRequest())
        // The fake model answers with the request itself: it was asked.
        #expect(try await setup.finished() == "gotowe")
        #expect(driver.recipes.recipe(for: request) != nil)
        #expect(!driver.steer("za późno"))
    }

    @Test("A mark for the next request ends with it, also when no model was needed")
    func marksEndWithTheirRequest() async throws {
        let setup = try Setup(), driver = setup.harness.driver
        driver.workBehindNext()
        driver.askNext(about: Data([1]))
        #expect(try await setup.answer("raz") == "raz")
        #expect(driver.runningClaudeTurn?.staysBehind != true)
        setup.harness.collector.clear()
        driver.submitRequest("czekaj")
        for _ in 0..<300 where !driver.brainIsAsking || driver.runningClaudeTurn == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(driver.runningClaudeTurn?.staysBehind == false && driver.runningClaudeTurn?.fragment == nil)
        setup.harness.session.cancelCurrentRequest()
    }

    @Test("Wyślij waits for a real click, whatever the policy")
    func sendingAsks() async throws {
        let setup = try Setup(policy: .always)
        setup.harness.driver.submitRequest("klik Wyślij; gotowe")
        try await setup.wait(Self.isConfirm)
        #expect(!setup.harness.postedAnything())
        #expect(!setup.harness.session.confirmPendingRequest())
        setup.confirm()
        #expect(setup.harness.session.confirmPendingRequest())
        #expect(try await setup.finished().hasPrefix("OK "))
        #expect(setup.harness.postedAnything())
    }

    @Test("A no stops the request, and the next one works", arguments: Kind.allCases)
    func refusing(kind: Kind) async throws {
        let setup = try Setup(kind)
        setup.harness.driver.submitRequest("klik Wyślij; gotowe")
        try await setup.wait(Self.isConfirm)
        setup.harness.session.cancelCurrentRequest()
        try await setup.wait { if case .responseDone(.cancelled) = $0 { true } else { false } }
        #expect(!setup.harness.postedAnything())
        setup.harness.driver.submitRequest("nadal działa")
        try await setup.wait { if case .responseDone(.completed) = $0 { true } else { false } }
        #expect(setup.harness.session.snapshot.proposedAction?.text == "nadal działa")
    }

    @Test("Stopping while Claude thinks frees the bar at once", arguments: Kind.allCases)
    func stopsThinking(kind: Kind) async throws {
        let setup = try Setup(kind)
        setup.harness.driver.submitRequest("czekaj")
        try await Task.sleep(for: .milliseconds(400))
        let started = LiveClock.nowMs()
        setup.harness.session.cancelCurrentRequest()
        try await setup.wait { if case .responseDone(.cancelled) = $0 { true } else { false } }
        #expect(LiveClock.nowMs() - started < 500)
        setup.harness.driver.submitRequest("dalej żyje")
        try await setup.wait { if case .responseDone(.completed) = $0 { true } else { false } }
        #expect(setup.harness.session.snapshot.proposedAction?.text == "dalej żyje")
    }

    @Test("Passwords are left to the person, and secret apps stay closed", arguments: Kind.allCases)
    func secrets(kind: Kind) async throws {
        let setup = try Setup(kind)
        #expect(try await setup.answer("wpisz Hasło=tajne").hasPrefix("BŁĄD "))
        #expect(!setup.harness.postedAnything())
        let locked = try Setup(kind)
        locked.harness.driver.targetOverride = TargetInfo(appName: "Terminal", pid: 4242)
        locked.harness.driver.frontAppOverride = FrontAppInfo(name: "Terminal", bundleId: nil)
        locked.harness.front.set(pid: 4242, name: "Terminal")
        #expect(try await locked.answer("klik Załącz plik").hasPrefix("BŁĄD "))
        #expect(!locked.harness.postedAnything())
    }

    @Test("The person can change the brain between requests")
    func switching() async throws {
        let first = try Setup(.claude), second = try Setup(.codex)
        #expect(try await first.answer("raz") == "raz")
        first.harness.driver.use(second.brain)
        first.harness.driver.submitRequest("dwa")
        try await first.harness.collector.waitUntil { events in
            events.count { if case .responseDone(.completed) = $0 { true } else { false } } == 2
        }
        #expect(first.harness.session.snapshot.proposedAction?.text == "dwa")
        #expect(await first.harness.driver.answerOwn(AgentCall(tool: .look, client: "", session: first.brain.token), token: second.brain.token).isError)
    }

    @Test("After a step the model hears only what is new, or a new window whole")
    func news() {
        let turn = ClaudeTurn()
        turn.noteShown("App: A\nWindow: W\nraz\ndwa\ntrzy\ncztery")
        #expect(turn.news(in: "App: A\nWindow: W\nraz\ndwa\ntrzy\ncztery") == "")
        #expect(turn.news(in: "App: A\nWindow: W\nraz\ndwa\ntrzy\npięć") == "Gone from the window (1):\ncztery\nNew in the window:\npięć")
        #expect(turn.news(in: "App: A\nWindow: Inne\nraz\ndwa\ntrzy\npięć").hasPrefix("The window now:\nApp: A"))
    }

    @Test("What the person adds reaches the running request, also when it comes late", arguments: Kind.allCases)
    func adding(kind: Kind) async throws {
        for (request, answer) in [("sluchaj; koniec", "Użytkownik dopowiada w trakcie pracy: na zielono | koniec"),
            ("wolno; koniec", "potem: Użytkownik dopowiada w trakcie pracy: na zielono")] {
            let setup = try Setup(kind)
            setup.harness.driver.submitRequest(request)
            for _ in 0..<300 where !setup.harness.driver.brainIsAsking { try await Task.sleep(for: .milliseconds(10)) }
            try await Task.sleep(for: .milliseconds(250))
            #expect(await setup.harness.driver.holdSteps())
            #expect(setup.harness.driver.steer("na zielono"))
            #expect(try await setup.finished() == answer)
            #expect(!setup.harness.driver.steer("za późno"))
            #expect(await !setup.harness.driver.holdSteps())
        }
    }

    @Test("No step begins while the person adds something, and what was planned is dropped")
    func holding() async throws {
        let setup = try Setup(), driver = setup.harness.driver
        driver.submitRequest("czekaj")
        for _ in 0..<300 where !driver.brainIsAsking || driver.runningClaudeTurn == nil { try await Task.sleep(for: .milliseconds(10)) }
        let token = setup.brain.token
        func press() -> Task<AgentReply, Never> {
            Task {
                var call = AgentCall(tool: .press, client: "", session: token)
                call.keys = "tab"
                return await driver.answerOwn(call, token: token)
            }
        }
        _ = await driver.answerOwn(AgentCall(tool: .look, client: "", session: token), token: token)
        #expect(await driver.holdSteps())
        let dropped = press()
        try await Task.sleep(for: .milliseconds(300))
        #expect(!setup.harness.postedAnything())
        #expect(driver.steer("jednak nie"))
        #expect(await dropped.value.text.contains("has just added something"))
        #expect(!setup.harness.postedAnything())
        try await Task.sleep(for: .milliseconds(300))
        #expect(await driver.holdSteps())
        let waiting = press()
        try await Task.sleep(for: .milliseconds(300))
        #expect(!setup.harness.postedAnything())
        driver.releaseSteps()
        #expect(await !waiting.value.isError)
        #expect(setup.harness.postedAnything())
        setup.harness.session.cancelCurrentRequest()
    }

    @Test("Pointing marks the place and touches nothing; a place in a picture is clicked by its name")
    func pointing() async throws {
        let setup = try Setup(), driver = setup.harness.driver, token = setup.brain.token
        nonisolated(unsafe) var marks: [(CGRect, String)] = []
        driver.markShown = { place, note, _ in marks.append((place, note)) }
        driver.submitRequest("czekaj")
        for _ in 0..<300 where !driver.brainIsAsking || driver.runningClaudeTurn == nil { try await Task.sleep(for: .milliseconds(10)) }
        func call(_ tool: AgentCall.Tool, id: String? = nil, at place: (Double, Double)? = nil, note: String? = nil) async -> AgentReply {
            var call = AgentCall(tool: tool, client: "", session: token)
            (call.id, call.x, call.y, call.note) = (id, place?.0, place?.1, note)
            return await driver.answerOwn(call, token: token)
        }
        let window = await call(.look).text
        let id = try #require(window.firstMatch(of: /\[(e\d+)\][^“\n]*“Załącz plik”/)?.1)
        #expect(await !call(.show, id: String(id), note: "Tutaj").isError)
        #expect(await !call(.show, at: (0.5, 0.5)).isError)
        #expect(await call(.show, id: "e999").isError)
        #expect(await call(.show, at: (1.5, 0.5)).isError)
        #expect(marks.count == 2 && marks[0].1 == "Tutaj" && marks[0].0.width > 0 && marks[1].0.midX == 500)
        #expect(!setup.harness.postedAnything())
        #expect(await call(.click, at: (0.5, 0.5)).text.contains("note"))
        try await Task.sleep(for: .milliseconds(300))
        #expect(await !call(.click, at: (0.5, 0.5), note: "zielone pole").isError)
        #expect(setup.harness.postedAnything())
        try await Task.sleep(for: .milliseconds(300))
        // A risky name asks here as well.
        async let risky = call(.click, at: (0.2, 0.2), note: "Kup teraz")
        try await setup.wait(Self.isConfirm)
        setup.harness.session.cancelCurrentRequest()
        #expect(await risky.isError)
    }

    @Test("A batch stops at the first step that fails, and a risky one in it still asks")
    func batches() async throws {
        let setup = try Setup(policy: .always), driver = setup.harness.driver, token = setup.brain.token
        driver.submitRequest("czekaj")
        for _ in 0..<300 where !driver.brainIsAsking || driver.runningClaudeTurn == nil { try await Task.sleep(for: .milliseconds(10)) }
        var look = AgentCall(tool: .look, client: "", session: token)
        let window = await driver.answerOwn(look, token: token).text
        func id(_ name: String) throws -> String {
            String(try #require(window.firstMatch(of: try Regex("\\[(e\\d+)\\][^“\n]*“\(name)”"))?.output[1].substring))
        }
        func step(_ tool: AgentCall.Tool, _ id: String, text: String? = nil, value: String? = nil) -> AgentCall {
            var call = AgentCall(tool: tool, client: "", session: token)
            (call.id, call.text, call.value) = (id, text, value)
            return call
        }
        look.tool = .steps
        look.steps = [step(.type, try id("Temat"), text: "Oferta"), step(.click, "e999"), step(.click, try id("Załącz plik"))]
        let stopped = await driver.answerOwn(look, token: token)
        #expect(stopped.isError && stopped.text.contains("Step 2 of 3"))
        #expect(driver.runningClaudeTurn?.steps.count == 1)
        try await Task.sleep(for: .milliseconds(300))
        look.steps = [step(.set, try id("Temat"), value: "Nowy"), step(.click, try id("Załącz plik"))]
        #expect(await driver.answerOwn(look, token: token).text.contains("All 2 steps done"))
        look.steps = [step(.type, try id("Temat"), text: "x"), step(.click, try id("Wyślij")), step(.click, try id("Załącz plik"))]
        async let asked = driver.answerOwn(look, token: token)
        try await setup.wait(Self.isConfirm)
        let done = driver.runningClaudeTurn?.steps.count
        setup.harness.session.cancelCurrentRequest()
        #expect(await asked.isError)
        #expect(done == 4)
    }

    @Test("Typing never presses a button", arguments: Kind.allCases)
    func typingOnAButton(kind: Kind) async throws {
        let setup = try Setup(kind)
        #expect(try await setup.answer("wpisz Załącz plik=x").contains("no text field"))
        #expect(!setup.harness.postedAnything())
    }

    @Test("After a failed step the rest of what was asked at once is not done")
    func restOfABatch() async throws {
        let setup = try Setup()
        setup.harness.driver.submitRequest("czekaj")
        for _ in 0..<200 where !setup.harness.driver.brainIsAsking || setup.harness.driver.runningClaudeTurn == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        func call(_ tool: AgentCall.Tool, id: String? = nil, keys: String? = nil) async -> AgentReply {
            var call = AgentCall(tool: tool, client: "", session: setup.brain.token)
            (call.id, call.keys) = (id, keys)
            return await setup.harness.driver.answerOwn(call, token: setup.brain.token)
        }
        #expect(await call(.click, id: "e999").isError)
        #expect(await call(.press, keys: "tab").text.contains("the step before it failed"))
        #expect(!setup.harness.postedAnything())
        try await Task.sleep(for: .milliseconds(400))
        #expect(await !call(.press, keys: "tab").isError)
        setup.harness.session.cancelCurrentRequest()
        // What comes late does nothing in the next request either.
        #expect(await call(.press, keys: "tab").isError)
    }

    @Test("Codex that could not open a conversation tries again")
    func codexOpensAgain() async throws {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("sf-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let script = folder.appendingPathComponent("codex")
        try #"""
            #!/usr/bin/python3
            import json, sys
            opened = 0
            for line in sys.stdin:
                m = json.loads(line)
                if m.get("method") == "thread/start":
                    opened += 1
                    print(json.dumps({"id": m["id"], "error": {"message": "zły model"}} if opened < 3 else {"id": m["id"], "result": {"thread": {"id": "t"}}}), flush=True)
                elif m.get("method") == "turn/start":
                    print(json.dumps({"id": m["id"], "result": {"turn": {"id": "u"}}}), flush=True)
                    print(json.dumps({"method": "turn/completed", "params": {"turn": {"id": "u", "status": "completed"}}}), flush=True)
            """#.replacingOccurrences(of: "            ", with: "", options: [], range: nil).write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        let brain = CodexBrain(executable: script, relay: script, socket: folder.appendingPathComponent("s"))
        defer { brain.reset() }
        brain.warm()
        try await Task.sleep(for: .milliseconds(600))
        func ask() async -> BrainEvent { await withCheckedContinuation { done in brain.ask("x") { done.resume(returning: $0) } } }
        #expect(await ask() == .failed("Codex zgłosił błąd: zły model"))
        #expect(await ask() == .done(""))
    }

    @Test("A tool of an add-on runs only after a yes, and one that changes something asks every time")
    func consent() async throws {
        let setup = try Setup()
        final class Asked: @unchecked Sendable { let lock = NSLock(); var count = 0; var answer = PermissionAnswer.showOnly }
        let asked = Asked()
        setup.harness.driver.allowedTools = AllowedTools(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + UUID().uuidString)!)
        setup.harness.driver.askConsent = { _ in asked.lock.withLock { asked.count += 1; return asked.answer } }
        func ask(_ tool: String) async -> String {
            var call = AgentCall(tool: .consent, client: "", session: setup.brain.token)
            (call.toolName, call.input) = (tool, #"{"kwota":10}"#)
            let text = await setup.harness.driver.answerOwn(call, token: setup.brain.token).text
            return ((try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any])?["behavior"] as? String ?? "brak"
        }
        // No request, no consent.
        #expect(await ask("mcp__bank__get_saldo") == "brak" && asked.count == 0)
        setup.harness.driver.submitRequest("czekaj")
        for _ in 0..<200 where setup.harness.driver.runningClaudeTurn == nil || !setup.harness.driver.brainIsAsking { try await Task.sleep(for: .milliseconds(10)) }
        #expect(await ask("mcp__bank__get_saldo") == "deny")
        asked.answer = .always
        #expect(await ask("mcp__bank__get_saldo") == "allow" && asked.count == 2)
        #expect(await ask("mcp__bank__get_saldo") == "allow" && asked.count == 2)
        #expect(await ask("mcp__bank__send_przelew") == "allow" && asked.count == 3)
        #expect(await ask("mcp__bank__send_przelew") == "allow" && asked.count == 4)
        setup.harness.session.cancelCurrentRequest()
    }

    @Test("Codex starts without the person's own servers")
    func codexServers() {
        let config = "[mcp_servers.jeden]\ncommand = 1\n[mcp_servers.jeden.tools.a]\n# [mcp_servers.nie]\n[mcp_servers.dwa-b]\n[inne]"
        #expect(CodexBrain.serverNames(in: config) == ["jeden", "dwa-b"])
    }

    @Test("Calls without the token, or after the request, do nothing")
    func strangers() async throws {
        let setup = try Setup()
        let stranger = AgentCall(tool: .look, client: "x", session: "zgaduję")
        #expect(await setup.harness.driver.answerOwn(stranger, token: setup.brain.token).isError)
        let late = AgentCall(tool: .look, client: "x", session: setup.brain.token)
        #expect(await setup.harness.driver.answerOwn(late, token: setup.brain.token).isError)
    }

    @Test("Without Claude the person hears why")
    func missing() async throws {
        let setup = try Setup()
        let none = ClaudeBrain(executable: nil, relay: setup.folder, socket: setup.folder.appendingPathComponent("n"))
        setup.harness.driver.use(none)
        setup.harness.driver.submitRequest("cokolwiek")
        try await setup.wait { if case .responseDone(.failed) = $0 { true } else { false } }
        #expect(setup.harness.session.snapshot.statusText?.contains("Claude Code") == true)
    }
}
