import Foundation
import PirxCore
import PirxSession
import Testing

@testable import PirxBar

@MainActor @Suite struct VoiceTests {
    private func makeVoice() -> (VoiceInput, opened: () -> [String], sent: () -> Int) {
        final class Seen { var urls: [String] = []; var sent = 0 }
        let seen = Seen()
        let voice = VoiceInput(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + UUID().uuidString)!)
        voice.open = { seen.urls.append($0.absoluteString) }
        voice.finished = { seen.sent += 1 }
        voice.settleTime = .milliseconds(60)
        voice.pasteTime = .milliseconds(60)
        voice.writeLimit = .milliseconds(250)
        return (voice, { seen.urls }, { seen.sent })
    }

    private let flow = VoiceConnector.builtIn[0]

    @Test func dictationIsSentOnceWhenTheTextIsWhole() async throws {
        let (voice, opened, sent) = makeVoice()
        voice.start(flow)
        #expect(voice.phase == .listening)
        voice.stop(flow)
        #expect(opened() == ["wispr-flow://start-hands-free", "wispr-flow://stop-hands-free"])
        for _ in 0..<4 {
            voice.textChanged(isEmpty: false)
            try await Task.sleep(for: .milliseconds(20))
            #expect(sent() == 0)
        }
        try await Task.sleep(for: .milliseconds(120))
        #expect(sent() == 1 && voice.phase == .off)
    }

    @Test func typingIsNeverSentByItself() async throws {
        let (voice, _, sent) = makeVoice()
        voice.textChanged(isEmpty: false)
        try await Task.sleep(for: .milliseconds(120))
        #expect(sent() == 0)
    }

    @Test func nothingHeardGivesTheFieldBack() async throws {
        let (voice, _, sent) = makeVoice()
        voice.start(flow)
        voice.stop(flow)
        try await Task.sleep(for: .milliseconds(400))
        #expect(voice.phase == .off && sent() == 0)
    }

    @Test func cancellingSendsNothing() async throws {
        let (voice, opened, sent) = makeVoice()
        voice.start(flow)
        voice.textChanged(isEmpty: false)
        voice.cancel()
        try await Task.sleep(for: .milliseconds(120))
        #expect(sent() == 0 && opened().count == 1)
    }

    @Test func theTextCanWaitForTheEnterKey() async throws {
        let (voice, _, sent) = makeVoice()
        voice.sendsAtOnce = false
        voice.start(flow)
        voice.textChanged(isEmpty: false)
        try await Task.sleep(for: .milliseconds(120))
        #expect(sent() == 0 && voice.phase == .off)
    }

    @Test func aNewConnectorNeedsOnlyAFile() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("glos-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try #"[{"id":"inny","name":"Inny","bundleId":"a.b","start":"inny://mow"}]"#.write(to: file, atomically: true, encoding: .utf8)
        #expect(VoiceConnector.available(file: file, ready: [], isInstalled: { _ in true }).map(\.id) == ["inny", "wispr", "claude"])
        #expect(VoiceConnector.available(file: file, ready: [], isInstalled: { $0 == "a.b" }).map(\.id) == ["inny"])
        #expect(VoiceConnector.available(file: file.appendingPathExtension("brak"), ready: [], isInstalled: { _ in false }).isEmpty)
    }
}

@Suite struct BarStateTests {
    private func snapshot(_ events: [SessionEvent]) -> SessionSnapshot {
        var snapshot = SessionSnapshot()
        for event in [.requestStarted(id: "1", text: "Wyślij")] + events { snapshot.apply(event) }
        return snapshot
    }

    private let send = ProposedAction(kind: .click, label: "Wyślij", p: nil, needsConfirmation: true, stage: .model)

    @Test func nothingToShowWithoutARequest() { #expect(BarState(SessionSnapshot()) == nil) }

    @Test func sendingIsAQuestionWithItsOwnWord() {
        let state = BarState(snapshot([
            .proposedAction(send), .confirmDetails(ConfirmationDetails(action: "Click", target: "x", app: "Mail")), .confirmRequest,
        ]))
        #expect(state == .confirm(question: "Kliknąć „Wyślij”?", detail: "W aplikacji Mail", yes: "Wyślij", note: nil))
    }

    @Test func aFailureSaysWhy() {
        let state = BarState(snapshot([.error("Claude nie odpowiedział."), .responseDone(.failed)]))
        #expect(state == .answer(request: "Wyślij", text: "Claude nie odpowiedział.", isError: true, isFinal: true))
    }

    @Test func itSaysWhatItIsDoing() {
        let open = ProposedAction(kind: .open, p: nil, needsConfirmation: false, stage: .model, app: "Mail")
        let doing = Step(title: "x", status: .current), done = Step(title: "x", status: .completed)
        #expect(BarState(snapshot([.stepsUpdated([doing]), .proposedAction(open)])) == .working("Otwieram Mail"))
        #expect(BarState(snapshot([.proposedAction(open), .stepsUpdated([done])])) == .working("Myślę"))
        let web = Step(title: "Szukam w internecie", status: .current, detail: "brain")
        #expect(BarState(snapshot([.proposedAction(open), .stepsUpdated([done, web])])) == .working("Szukam w internecie"))
    }

    @Test func aSavedNameStandsForTheWholeRequest() {
        let prefs = Prefs(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + UUID().uuidString)!)
        #expect(prefs.expanded("streść").hasPrefix("Streść to, co jest"))
        prefs.saved = [SavedRequest(name: "Żółw", text: "Zwolnij")]
        #expect(prefs.expanded(" zolw ") == "Zwolnij")
        #expect(prefs.expanded("żółw morski") == "żółw morski")
        #expect(prefs.expanded("streść") == "streść")
    }

    @MainActor @Test func onlyConfirmationsLeaveByThemselves() {
        func time(_ text: String, steps: Int, isError: Bool = false) -> Double? {
            AppDelegate.timeOnScreen(.answer(request: "x", text: text, isError: isError, isFinal: true), steps: steps)
        }
        #expect(time("Gotowe.", steps: 1) == 2)
        #expect(time("Wpisałem „mleko”.", steps: 2) == 8)
        #expect(time("Do kogo wysłać?", steps: 2) == nil)
        #expect(time("Spotkanie jest o 10:00.", steps: 0) == nil)
        #expect(time("Nie udało się.", steps: 1, isError: true) == nil)
    }

    @MainActor @Test func notesStayOnTheScreen() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 870), size = CGSize(width: 200, height: 30)
        for spot in [CGRect(x: 0, y: 0, width: 40, height: 20), CGRect(x: 1410, y: 850, width: 30, height: 20), screen, CGRect(x: 600, y: 400, width: 50, height: 20)] {
            #expect(screen.contains(Marks.notePlace(size, next: spot, on: screen)))
        }
    }

    @MainActor @Test func theBarCoversNoMark() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 870), size = CGSize(width: 440, height: 150)
        #expect(BarPanel.place(size, on: screen, avoiding: []).midX == 720)
        for taken in [[CGRect(x: 700, y: 800, width: 40, height: 40)], [CGRect(x: 0, y: 800, width: 1440, height: 40)],
            [CGRect(x: 0, y: 700, width: 1440, height: 40), CGRect(x: 0, y: 60, width: 200, height: 40)]] {
            let place = BarPanel.place(size, on: screen, avoiding: taken)
            #expect(screen.contains(place) && !taken.contains { $0.intersects(place) })
        }
        let first = CGRect(x: 600, y: 400, width: 200, height: 30)
        #expect(!Marks.notePlace(first.size, next: CGRect(x: 650, y: 436, width: 50, height: 20), on: screen, avoiding: [first]).intersects(first))
    }

    @Test func ownShortcutIsRecognized() {
        #expect(KeyChoice.option.matches([.maskAlternate, .maskNonCoalesced]) && !KeyChoice.option.matches([]))
        #expect(!KeyChoice.option.matches([.maskAlternate, .maskCommand]) && KeyChoice.commandShift.matches([.maskCommand, .maskShift]))
    }

    @Test func historyBecomesRequests() {
        func entry(_ request: String, _ result: String, _ seconds: Double) -> ActionLogEntry {
            ActionLogEntry(timestamp: Date(timeIntervalSince1970: seconds), request: request, action: "click", app: "Safari", result: result)
        }
        let all = Recent.load([
            entry("a", "done", 0), entry("a", "failed: x", 10), entry("b", "stopped", 20), entry("", "done", 25), entry("a", "done (no visible change)", 5000),
        ])
        #expect(all.map(\.request) == ["a", "b", "a"] && all.map(\.outcome) == [.done, .stopped, .failed])
        #expect(all.map(\.steps.count) == [1, 1, 2] && all[2].steps.map(\.isDone) == [true, false])
        let used = Recent.load([entry("Zapisz", "done", 0), ActionLogEntry(timestamp: Date(timeIntervalSince1970: 1), request: "Zapisz", action: "use", target: "18200/9100", result: "done")])
        #expect(used.count == 1 && used[0].use == BrainUse(tokens: 18200, cached: 9100) && used[0].steps.count == 1 && used[0].useWords?.contains("18") == true)
        var told = ActionLogEntry(timestamp: Date(timeIntervalSince1970: 1), request: "Zapisz", action: "use", target: "18200/9100", result: "done")
        told.sent = SentAway(to: "Anthropic (Claude)", from: ["Safari", "Finder"], pictures: 2)
        let kept = try! JSONDecoder().decode(ActionLogEntry.self, from: JSONEncoder().encode(told))
        #expect(Recent.load([entry("Zapisz", "done", 0), kept])[0].sentWords?.contains("Safari, Finder") == true)
        told.sent = SentAway()
        #expect(Recent.load([entry("Zapisz", "done", 0), told])[0].sentWords == L("Żaden model nie dostał treści") && used[0].sentWords == nil)
        let session = Recent.load([entry("Claude Code · strona", "done", 0), entry("Claude Code · strona", "done", 500), entry("Claude Code · strona", "done", 1000)])
        #expect(session.count == 1 && session[0].isSession && session[0].steps.count == 3)
        #expect(["1 zapisane", "3 zapisane", "5 zapisanych", "12 zapisanych", "22 zapisane"] == [1, 3, 5, 12, 22].map { "\($0) \(polishCount($0, "zapisane", "zapisane", "zapisanych"))" })
    }

    @Test func stoppingIsNoError() {
        let state = BarState(snapshot([.proposedAction(send), .responseDone(.cancelled)]))
        #expect(state == .answer(request: "Wyślij", text: "Zatrzymane.", isError: false, isFinal: true))
    }
}

@MainActor @Suite struct ShortcutTests {
    private func press(forMs duration: Int) async throws -> [String] {
        var heard: [String] = []
        let key = TapOrHold()
        key.holdAfter = .milliseconds(80)
        key.tapped = { heard.append("pisz") }
        key.holdBegan = { heard.append("mów") }
        key.holdEnded = { heard.append("koniec") }
        key.down()
        key.down()
        try await Task.sleep(for: .milliseconds(duration))
        key.up()
        try await Task.sleep(for: .milliseconds(150))
        return heard
    }

    @Test func aTapTypesAndAHoldSpeaks() async throws {
        #expect(try await press(forMs: 10) == ["pisz"])
        #expect(try await press(forMs: 250) == ["mów", "koniec"])
    }
}
