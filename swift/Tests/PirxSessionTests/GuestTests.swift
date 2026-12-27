import Foundation
import PirxCore
import Testing
@testable import PirxSession

@Suite struct GuestTests {
    private final class Lines: @unchecked Sendable {
        private let lock = NSLock()
        private var answers: [Int: (text: String, isError: Bool)] = [:]
        func add(_ data: Data) {
            guard let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let id = message["id"] as? Int, let result = message["result"] as? [String: Any],
                let text = (result["content"] as? [[String: Any]])?.first?["text"] as? String else { return }
            lock.withLock { answers[id] = (text, result["isError"] as? Bool ?? false) }
        }
        func answer(_ id: Int) async throws -> (text: String, isError: Bool) {
            for _ in 0..<1200 {
                if let answer = lock.withLock({ answers[id] }) { return answer }
                try await Task.sleep(for: .milliseconds(10))
            }
            throw CancellationError()
        }
    }

    private func call(_ id: Int, _ tool: String, _ arguments: String = "{}") -> String {
        #"{"jsonrpc":"2.0","id":\#(id),"method":"tools/call","params":{"name":"\#(tool)","arguments":\#(arguments)}}"#
    }

    /// Asks until it is there, as a session does.
    private func answerToSlowStep(_ relay: AgentRelay, _ lines: Lines, from first: Int) async throws -> String {
        for id in first..<first + 30 {
            relay.receive(call(id, "wait"))
            let answer = try await lines.answer(id).text
            if answer != AgentRelay.stillWaiting.text { return answer }
        }
        return ""
    }

    private func socket() -> URL { URL(fileURLWithPath: "/tmp/pirx-\(UUID().uuidString.prefix(8)).sock") }

    @Test("A session gets a copy of its own, a slow step is not lost, and `done` ends the copy")
    func session() async throws {
        let door = socket(), room = socket(), lines = Lines()
        let app = AgentServer(url: door) { call in AgentReply(call.tool == .begin ? room.path : "wrong door", isError: call.tool != .begin) }
        let copy = AgentServer(url: room) { call in
            // Waits for the person.
            if call.tool == .click { try? await Task.sleep(for: .milliseconds(5000)) }
            return AgentReply("did \(call.tool.rawValue)")
        }
        #expect(app.start() && copy.start())
        defer { app.stop(); copy.stop() }
        let relay = AgentRelay(url: door, isGuest: true, patienceMs: 2000, wakeApp: { false }) { lines.add($0) }

        relay.receive(call(1, "look"))
        #expect(try await lines.answer(1).text == "did look")
        relay.receive(call(2, "click", #"{"id":"e1"}"#))
        #expect(try await lines.answer(2).text == AgentRelay.stillWaiting.text)
        // Another step does not slip in before the answer.
        relay.receive(call(3, "press", #"{"keys":"tab"}"#))
        #expect(try await lines.answer(3).text == AgentRelay.stillWaiting.text)
        #expect(try await answerToSlowStep(relay, lines, from: 40) == "did click")
        relay.receive(call(6, "done"))
        #expect(try await lines.answer(6).text == "did done")
        // The next piece of work has a copy started again.
        relay.receive(call(7, "look"))
        #expect(try await lines.answer(7).text == "did look")
    }

    @Test("A cancelled call keeps the copy, and the answer to a slow step waits for the next one that asks")
    func cancelled() async throws {
        let door = socket(), room = socket(), lines = Lines(), begun = Counter(), clicked = Counter(), left = Counter()
        let app = AgentServer(url: door) { _ in begun.add(); return AgentReply(room.path) }
        let copy = AgentServer(url: room) { call in
            if call.tool == .look { try? await Task.sleep(for: .seconds(9)) }
            if call.tool == .click {
                clicked.add()
                try? await Task.sleep(for: .milliseconds(5000))
            }
            if call.tool == .done { left.add() }
            return AgentReply("did \(call.tool.rawValue)")
        }
        #expect(app.start() && copy.start())
        defer { app.stop(); copy.stop() }
        let relay = AgentRelay(url: door, isGuest: true, patienceMs: 2000, wakeApp: { false }) { lines.add($0) }
        func cancel(_ id: Int) { relay.receive(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":\#(id)}}"#) }
        relay.receive(call(1, "look"))
        try await Task.sleep(for: .milliseconds(150))
        cancel(1)
        relay.receive(call(2, "click", #"{"id":"e1"}"#))
        #expect(try await lines.answer(2).text == AgentRelay.stillWaiting.text)
        relay.receive(call(3, "wait"))
        cancel(3)
        #expect(try await answerToSlowStep(relay, lines, from: 40) == "did click")
        #expect(begun.count == 1 && clicked.count == 1)
        // A step that is broken off ends the copy, and nobody is told that the person did it.
        relay.receive(call(80, "click", #"{"id":"e1"}"#))
        try await Task.sleep(for: .milliseconds(400))
        cancel(80)
        relay.receive(call(81, "files", #"{"name":"a"}"#))
        #expect(try await lines.answer(81).text == "did files")
        #expect(begun.count == 2 && left.count == 1)
        // The terminal is closed in the middle of a step: the copy hears that it can go.
        relay.receive(call(5, "look"))
        try await Task.sleep(for: .milliseconds(100))
        let start = Date()
        relay.stopAll()
        #expect(left.count == 2 && Date().timeIntervalSince(start) < 6)
    }

    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        var count: Int { lock.withLock { value } }
        func add() { lock.withLock { value += 1 } }
    }

    @Test("What the person blocks is blocked for a session too, and what they allow is not allowed to it")
    func blocked() throws {
        let names = ["pirx.a.\(UUID())", "pirx.b.\(UUID())"], own = try #require(UserDefaults(suiteName: names[0])), guest = try #require(UserDefaults(suiteName: names[1]))
        defer { own.removePersistentDomain(forName: names[0]); guest.removePersistentDomain(forName: names[1]) }
        LiveSettings(defaults: own).blockApp(bundleId: "pl.bank", name: "Bank")
        LiveSettings(defaults: own).allowApp(bundleId: "com.apple.mail", name: "Mail")
        let settings = LiveSettings(defaults: guest, alsoBlockedIn: own)
        #expect(settings.isBlocked(bundleId: "pl.bank", name: "Bank") && settings.blockedApps.count == 1 && settings.allowedApps.isEmpty)
    }

    @Test("Without the app the session hears what to do, and a closed copy is told apart")
    func away() async throws {
        let door = socket(), lines = Lines()
        let relay = AgentRelay(url: door, isGuest: true, wakeApp: { false }) { lines.add($0) }
        relay.receive(call(1, "look"))
        #expect(try await lines.answer(1).text == AgentRelay.unavailable)
        let app = AgentServer(url: door) { _ in AgentReply("/tmp/pirx-nobody.sock") }
        #expect(app.start())
        defer { app.stop() }
        relay.receive(call(2, "look"))
        let answer = try await lines.answer(2)
        #expect(answer.isError && answer.text.contains("has ended this piece of work"))
    }

    @Test("After a long pause a session gets a new copy at once, unless its call is about the old one")
    func longPause() async throws {
        let door = socket(), place = socket(), lines = Lines(), begun = Counter()
        let app = AgentServer(url: door) { _ in
            begun.add()
            return AgentReply(place.path)
        }
        #expect(app.start())
        defer { app.stop() }
        let relay = AgentRelay(url: door, session: "cicha", isGuest: true, wakeApp: { false }) { lines.add($0) }
        func copy() -> AgentServer { AgentServer(url: place) { AgentReply("Read by \($0.tool.rawValue)") } }
        var one = copy()
        #expect(one.start())
        relay.receive(call(1, "look"))
        #expect(try await lines.answer(1).text == "Read by look" && begun.count == 1)
        one.stop()
        GuestBrain(token: "cicha", socket: place).finishQuietly()
        relay.receive(call(2, "wait", "{\"text\":\"x\"}"))
        #expect(try await lines.answer(2).isError)
        // The old copy is forgotten by now; the next one answers.
        one = copy()
        #expect(one.start())
        relay.receive(call(3, "look"))
        #expect(try await lines.answer(3).text == "Read by look" && begun.count == 2)
        one.stop()
        // The copy of another session has its place now.
        let other = AgentServer(url: place) { _ in ClaudeTurn.notAllowed }
        #expect(other.start())
        relay.receive(call(4, "look"))
        #expect(try await lines.answer(4).text.contains("because the person closed it"))
        other.stop()
    }

    @Test("What the person adds goes with the next reply, and nothing is asked after a stop")
    func brain() async {
        let brain = GuestBrain(token: "t", socket: socket())
        #expect(!brain.steer("too early") && !brain.isOver)
        brain.ask("") { _ in }
        #expect(brain.isAsking && brain.steer("na lewo") && brain.hasUnread)
        await brain.ready()
        #expect(brain.quietSeconds == 0)
        #expect(brain.complete(AgentReply("ok")).text.hasSuffix("na lewo") && brain.complete(AgentReply("ok")).text == "ok")
        brain.interrupt()
        #expect(brain.isOver && !brain.steer("late"))
    }

    @Test("A session asks once about a button, one that works alone never, and about money both do")
    func questions() {
        func click(_ label: String) -> PlannedAction { .click(element: Element(id: "", role: "AXButton", label: label, x: 0, y: 0, width: 9, height: 9, enabled: true), x: 0, y: 0) }
        func session(alone: Bool) -> (RealSession, GuestBrain) {
            let real = RealSession(micEnabled: false, liveSettings: .showOnly()), brain = GuestBrain(token: UUID().uuidString, socket: socket(), worksAlone: alone)
            real.use(brain)
            return (real, brain)
        }
        let (asking, brain) = session(alone: false), (alone, _) = session(alone: true), chrome = "com.google.Chrome"
        defer { asking.stopHelpers(); alone.stopHelpers() }
        #expect(!asking.goesAlone(click("Anuluj subskrypcję"), bundleId: chrome, dialog: nil))
        brain.noteYes(to: click("Anuluj subskrypcję"), in: chrome)
        #expect(asking.goesAlone(click("Anuluj subskrypcję"), bundleId: chrome, dialog: nil))
        #expect(!asking.goesAlone(click("Usuń"), bundleId: chrome, dialog: nil) && !asking.goesAlone(click("Anuluj subskrypcję"), bundleId: "com.apple.Safari", dialog: nil))
        #expect(alone.goesAlone(click("Usuń"), bundleId: chrome, dialog: nil) && asking.goesAlone(.openURL(url: "https://a.pl", browser: nil), bundleId: chrome, dialog: nil))
        #expect(!alone.goesAlone(click("Kup teraz"), bundleId: chrome, dialog: nil) && !alone.goesAlone(click("OK"), bundleId: chrome, dialog: "Potwierdź płatność 120 zł"))
    }

    @Test("What changed in the app is followed only when a step did it", arguments: [
        // No step yet: whatever shows is the person's.
        (nil, 0.0, false),
        // They clicked in that browser after the step began, or before and nothing since.
        (1000.0, 1500.0, false), (1000.0, 400.0, true), (1000.0, 0.0, true),
    ] as [(Double?, Double, Bool)])
    func otherWindow(step: Double?, pressed: Double, ours: Bool) { #expect(RealSession.isOurs(stepMs: step, pressedMs: pressed) == ours) }

    @Test("The tools of a session: none to approve, and the first ones need no search")
    func tools() {
        let names = AgentRelay.guestTools.compactMap { $0["name"] as? String }
        #expect(Set(["look", "steps", "set", "wait", "hand_over", "done"]).isSubset(of: names) && !names.contains("consent") && !names.contains("stop"))
        #expect(AgentRelay.guestTools.filter { $0["_meta"] != nil }.count == 7)
        #expect(AgentRelay.guestInstructions.count < 4096)
    }
}
