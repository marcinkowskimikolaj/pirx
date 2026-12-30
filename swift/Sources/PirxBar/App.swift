import AppKit
import Carbon.HIToolbox
import PirxCore
import PirxSession

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let appName = Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String ?? "Pirx"
    private let prefs = Prefs()
    private lazy var brain: (any Brain)? = guest ?? prefs.makeBrain(prefs.brain)
    /// W kopii dla sesji z terminala myśli ta sesja, a zgody ma osobne niż człowiek.
    private let guest = GuestBrain.ownToken.map { GuestBrain(token: $0, looksOnly: ProcessInfo.processInfo.environment[GuestBrain.looksOnlyKey] == "1", worksAlone: ProcessInfo.processInfo.environment[GuestBrain.aloneKey] == "1") }
    private lazy var brainKind = prefs.brain
    private let real = RealSession(liveSettings: GuestBrain.ownToken == nil ? LiveSettings() : .guests)
    private lazy var session = PirxSession(driver: real)
    private let model = BarModel()
    private lazy var panel = BarPanel(model: model, visibleInCaptures: arguments.contains("--widoczny"))
    private let ring = ClickRing()
    private let marks = Marks()
    private let voice = VoiceInput()
    private let guide = Guide()
    private let speaker = Speaker()
    private var snapshot = SessionSnapshot()
    private var statusItem: NSStatusItem?
    private let key = TapOrHold()
    private var shortcut: SpaceKey?
    private var fragmentShortcut: SpaceKey?
    private let fragmentKey = TapOrHold()
    /// Obrysowany kawałek ekranu, o który człowiek zaraz zapyta.
    private var fragment: Data? { didSet { model.hasFragment = fragment != nil } }
    private var shortcutChoice: KeyChoice?
    private lazy var settings = SettingsWindow(model: SettingsModel(prefs: prefs, live: real.liveSettings, voice: voice))
    /// Ostatnie polecenia, dla strzałki w górę.
    private var history: [String] = []
    private var monitors: [Any] = []
    private var hiding: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            guard await singleCopy.claim(within: .seconds(5)) else { return NSApp.terminate(nil) }
            start()
        }
    }

    /// Link „pirx://ask?text=…” ze skrótu macOS, strony albo notatki. Tylko wypełnia pole: otworzyć go może każda strona, więc Enter zostaje dla człowieka.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard Beside.slot == nil, let text = urls.lazy.compactMap(Self.request(in:)).first, !model.isAdding, !panel.isVisible || model.state.takesText else { return }
        // To, co człowiek właśnie pisze, zostaje.
        guard !panel.isKeyWindow || model.text.isEmpty else { return }
        if !panel.isKeyWindow { toggle() }
        (model.text, linkedAt) = (text, Date())
    }

    private var linkedAt = Date.distantPast

    static func request(in link: URL) -> String? {
        guard link.scheme?.lowercased() == "pirx", link.host()?.lowercased() == "ask", let text = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "text" })?.value else { return nil }
        let line = text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return line.isEmpty ? nil : String(line.prefix(500))
    }

    func applicationWillTerminate(_ notification: Notification) {
        brain?.reset()
        real.stopHelpers()
        AccountsPage.forgetCopied()
        beside.stopAll()
    }
    private let beside = Beside()
    private let singleCopy = SingleCopy()
    private let termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)

    /// Ta kopia ma jedno zadanie i znika, gdy człowiek zamknie odpowiedź.
    /// Kopia dla sesji z terminala: jedno długie zadanie, którego kroki podaje ta sesja.
    private func workFor(_ client: String) {
        guard let guest else { return NSApp.terminate(nil) }
        real.workBehindNext()
        start(client)
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, getppid() != 1 else { return NSApp.terminate(nil) }
                if guest.isOver { return self.leaveSoon() }
                // Sesja zapomniała skończyć.
                if guest.quietSeconds > 600 { return guest.finishQuietly() }
                // Gdy sesja myśli dłużej, pasek nie wisi na ekranie.
                if guest.quietSeconds > 15, self.consent == nil, !self.model.isAdding { self.panel.hide() } else if !self.panel.isVisible { self.panel.show(typing: false) }
            }
        }
    }

    /// Człowiek widzi jeszcze przez chwilę, na czym stanęło.
    private func leaveSoon() {
        guard !isLeaving else { return }
        isLeaving = true
        Task {
            if case .answer(_, let text, _, _) = model.state, text != L("Gotowe.") { try? await Task.sleep(for: .seconds(5)) }
            NSApp.terminate(nil)
        }
    }
    private var isLeaving = false

    private func workBeside(_ request: String) {
        real.workBehindNext()
        start(request)
        staysOpen = true
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
            // Główny Pirx się zamknął.
            if getppid() == 1 { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        }
    }

    private func start() {
        ClaudeBrain.removeLeftovers()
        // `kill` i zamykanie kopii obok też mają po sobie sprzątać.
        // Pusta obsługa zamiast SIG_IGN: ignorowanie przeszłoby na uruchamiane programy i nie dałoby się ich zatrzymać.
        signal(SIGTERM, onSignal)
        termination.setEventHandler { NSApp.terminate(nil) }
        termination.resume()
        NSApp.mainMenu = editMenu()
        connectBar()
        connectSession()
        if Beside.slot == nil { installStatusItem() }
        key.tapped = { [weak self] in self?.toggle() }
        fragmentKey.tapped = { [weak self] in self?.askAboutFragment() }
        fragmentKey.holdBegan = { [weak self] in self?.askAboutFragment() }
        key.holdBegan = { [weak self] in self?.listen() }
        key.holdEnded = { [weak self] in self.map { $0.voice.stop($0.voice.connector) } }
        applyPrefs()
        NotificationCenter.default.addObserver(forName: Prefs.changed, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.applyPrefs() }
        }
        // Esc zatrzymuje pracę albo zamyka odpowiedź, w dowolnej aplikacji.
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Esc, który nacisnął sam Pirx, zamyka coś w aplikacji, a nie jego pracę.
            guard event.keyCode == UInt16(kVK_Escape), !event.isARepeat,
                event.cgEvent?.getIntegerValueField(.eventSourceUserData) != PIRX_EVENT_TAG else { return }
            MainActor.assumeIsolated { self?.escape() }
        } as Any]
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: nil) { [real] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            real.appCameForward(app.processIdentifier)
        }
        if let request = argument("--obok") { return workBeside(request) }
        if let client = argument("--gosc") { return workFor(client) }
        // Przy pomiarach nic nie rusza samo, chyba że mierzymy właśnie to.
        if argument("--polecenie") == nil || CommandLine.arguments.contains("--z-zegarem") {
            Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.startDue(); Updater.shared.checkDaily() } }
        }
        Updater.shared.checkDaily()
        if CGPreflightScreenCaptureAccess() { TextModel.prepare() }
        settings.model.setPolicy = { [weak self] in self?.session.setActingPolicy($0) }
        let real = real
        settings.model.loadHere = { await real.loadPirxModel() }
        settings.model.placesToLearn = { real.placesToLearn() }
        settings.model.learn = { [weak self] place, pid in
            guard let self, let app = NSRunningApplication(processIdentifier: pid) else { return }
            app.activate()
            Task {
                // Mapa powstaje z okna na wierzchu.
                for _ in 0..<30 where !app.isActive { try? await Task.sleep(for: .milliseconds(100)) }
                self.model.offer = .learn(place)
                self.answerOffer(true)
            }
        }
        settings.model.clearHistory = { [weak self] in
            ActionLog.shared.clear()
            self?.history = []
        }
        settings.model.teach = { [weak self] in
            NSApp.hide(nil)
            self?.startLesson()
        }
        settings.model.showDemo = { [weak self] in
            guard let self, snapshot.request == nil || snapshot.response != nil else { return nil }
            // Znanych dróg nie robi model na tym Macu.
            if prefs.brain == .here { return L("Pokaz działa z każdym mózgiem oprócz modelu Pirxa.") }
            do { try Demo.prepare() } catch { return L("Nie mogę zapisać próbnego pliku w Dokumentach.") }
            NSApp.hide(nil)
            start(Demo.request)
            staysOpen = true
            return nil
        }
        settings.model.tryIt = { [weak self] text in
            guard let self else { return }
            // „To okno” ma być oknem pod Konfiguracją, a nie nią samą.
            NSApp.hide(nil)
            Task {
                for _ in 0..<20 where NSWorkspace.shared.frontmostApplication?.processIdentifier == self.real.ownPid { try? await Task.sleep(for: .milliseconds(50)) }
                if !self.panel.isKeyWindow { self.toggle() }
                if !text.isEmpty { self.model.text = text }
            }
        }
        if !Prefs.isSetUp || arguments.contains("--pierwsze") {
            settings.model.isSettingUp = true
            if let at = arguments.firstIndex(of: "--pierwsze"), arguments.indices.contains(at + 1), let step = Int(arguments[at + 1]).flatMap(SetupStep.init) { settings.model.setupStep = step }
        }
        if settings.model.isSettingUp || arguments.contains("--konfiguracja") || !settings.model.accessibility || !prefs.brain.isReady {
            settings.show(argument("--konfiguracja").flatMap(SettingsTab.init) ?? .start)
        }
        // Kilka poleceń rozdzielonych „;;” wykonuje się po kolei, z pomiarem czasu.
        if arguments.contains("--kalibracja") { calibrateNow() }
        if arguments.contains("--przeciagnij") { DragHelp.shared.show { false } }
        if let requests = argument("--polecenie") { measure(requests.components(separatedBy: ";;")) }
    }

    /// Obcy agenci: te same pytania co zwykle i osobna zgoda na każdą aplikację.
    private func applyAgents() {
        guard Beside.slot == nil else { return }
        real.stopAgentTask(unlessAllowedBy: prefs.agentSettings)
        // Zmiana w Konfiguracji dotyczy też sesji, która właśnie pracuje.
        if let agentsBefore, agentsBefore != prefs.agents { beside.stopGuests() }
        agentsBefore = prefs.agents
        guard prefs.agents != .off || !prefs.hasChosenAgents else {
            agentServer?.stop()
            return agentServer = nil
        }
        guard agentServer == nil else { return }
        agentServer = AgentServer { [weak self] call in
            guard call.tool == .begin, let token = call.session else { return AgentReply("Start with `look`.", isError: true) }
            if !Prefs().hasChosenAgents, await self?.allowsAgents(call.client) != true {
                return AgentReply("The person does not let you work on this Mac. Do not ask again; they can change it in Pirx, \(AgentRelay.switchPlace).", isError: true)
            }
            let name = [GuestBrain.shownName(call.client), call.folder].compactMap { $0 }.joined(separator: " · ")
            guard let socket = await self?.beside.host(name, token: token, agents: Prefs().agents) else {
                return AgentReply("Two other tasks work beside Pirx already. Try again when one of them is done.", isError: true)
            }
            return AgentReply(socket)
        }
        agentServer?.start()
    }
    /// Pierwsza prośba obcego AI: jedno pytanie i jedno kliknięcie zamiast szukania ustawienia.
    private func allowsAgents(_ client: String) async -> Bool {
        if let askingAgents { return await askingAgents.value }
        let task = Task { () -> Bool in
            let alert = NSAlert(), name = client.isEmpty ? L("Twoje AI") : GuestBrain.shownName(client)
            alert.messageText = L("\(name) chce pracować na Twoim Macu")
            alert.informativeText = L("Będzie czytać okna i klikać przez Pirxa, gdy o coś poprosisz. O każdą nową aplikację i o ważne kroki Pirx jeszcze zapyta. Zmienisz to w Dodatkach.")
            alert.icon = Look.appIcon
            alert.addButton(withTitle: L("Pozwól"))
            alert.addButton(withTitle: L("Nie pozwalaj"))
            alert.window.level = .floating
            NSApp.activate()
            let yes = await withCheckedContinuation { done in
                // Nie zatrzymuje reszty Pirxa, jak zrobiłoby to runModal.
                alert.layout()
                alert.window.center()
                let host = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
                host.isReleasedWhenClosed = false
                host.level = .floating
                host.center()
                host.makeKeyAndOrderFront(nil)
                alert.beginSheetModal(for: host) { answer in
                    host.orderOut(nil)
                    done.resume(returning: answer == .alertFirstButtonReturn)
                }
            }
            prefs.agents = yes ? .act : .off
            settings.model.changed()
            return yes
        }
        askingAgents = task
        defer { askingAgents = nil }
        return await task.value
    }
    private var askingAgents: Task<Bool, Never>?
    private var agentServer: AgentServer?
    private var agentsBefore: Prefs.Agents?

    /// Skrót i mózg zmieniają się od razu, bez ponownego uruchamiania.
    private func applyPrefs() {
        real.learnsFromRequests = prefs.learns && guest == nil
        real.takesNotes = prefs.learns
        real.worksBehind = prefs.worksBehind
        real.stepLimit = prefs.stepLimit
        if !helpsOut { real.brainOwner = prefs.owner(of: prefs.brain) }
        applyAgents()
        if shortcutChoice != prefs.key, Beside.slot == nil {
            (shortcut, fragmentShortcut) = (nil, nil)
            shortcut = SpaceKey(carbon: prefs.key.carbon, key)
            fragmentShortcut = SpaceKey(carbon: prefs.key.fragment.carbon, id: 2, fragmentKey)
            shortcutChoice = prefs.key
            settings.model.isShortcutTaken = shortcut == nil
        }
        if guest == nil, brainKind != prefs.brain {
            brainKind = prefs.brain
            brain = prefs.makeBrain(prefs.brain)
            if let brain { real.use(brain) } else { real.usePirxModel() }
        }
    }

    // MARK: Sesja

    private func connectSession() {
        // Obrazka okna nikt nie ogląda, więc nie robimy zrzutu.
        real.thumbnailProvider = { _ in nil }
        real.clickFeedback = { [weak self] point in Task { @MainActor in self?.ring.show(at: point) } }
        real.willStartAgentStep = { [weak self] in await self?.giveKeyboardBack() }
        // Older choices this app does not offer: always ask before what cannot be undone.
        if ![.ask, .always].contains(real.liveSettings.policy) { real.setActingPolicy(.ask) }
        marks.changed = { [weak self] in self.map { $0.panel.avoiding = $0.marks.places } }
        real.markShown = { [weak self] frame, note, ref in Task { @MainActor in self?.marks.show(frame, note, following: ref) } }
        real.savedForm = { $0 == Demo.request ? SavedForm(template: $0) : Prefs().form(of: $0) }
        real.savedText = { Prefs().expanded($0) }
        real.savedMissing = { Prefs().missing(in: $0)?.gaps }
        real.savedNames = {
            Prefs().saved.filter { !$0.name.isEmpty && !$0.text.isEmpty && $0.when?.days != .once }.map { item in
                let gaps = Gaps.names(in: item.text)
                return item.name + (gaps.isEmpty ? "" : " (" + gaps.joined(separator: ", ") + ")")
            }
        }
        real.requestMade = { name, text in
            Task { @MainActor in
                Prefs().saved.append(SavedRequest(name: name, text: text))
            }
        }
        real.isTaken = { name, text in Prefs().saved.contains { foldedWords($0.name) == foldedWords(name) || foldedWords($0.text) == foldedWords(text) } }
        guide.next = { [weak self] question in
            guard let self, model.state.takesText, !panel.isKeyWindow else { return }
            marks.clear()
            model.state = .working(L("Patrzę, co dalej"))
            real.replaceRequest(question)
        }
        // Skrót w trakcie pracy otwiera dopowiadanie, a nie zatrzymuje kroku.
        real.mapWritten = { [weak self] map in Task { @MainActor in self?.model.offer = .keep(map) } }
        real.isOwnShortcut = { $0.type == .keyDown && $0.keyCode == 49 && Prefs().key.matches($0.flags) }
        real.onWatch = { result in Task { @MainActor [weak self] in await self?.tell(result) } }
        real.askConsent = { [weak self] tool in await self?.ask(about: tool) ?? .showOnly }
        let session = session
        if let brain { real.use(brain) } else { real.usePirxModel() }
        Task { [weak self] in
            for await event in session.events {
                if arguments.contains("--zdarzenia") { FileHandle.standardError.write(Data("\(Date().timeIntervalSince1970) \(event)\n".utf8)) }
                self?.snapshot.apply(event)
                self?.render()
                if case .responseDone = event, self?.settings.model.isSettingUp == true, self?.snapshot.response == .completed { self?.settings.model.hasFinishedOne = true }
                if case .responseDone = event, let done = self?.requestDone {
                    self?.requestDone = nil
                    done()
                }
            }
        }
        Task { await session.start() }
        Task.detached(priority: .utility) {
            _ = AppIndex.shared
            ActionLog.shared.expire()
        }
    }

    private func submit(_ text: String) {
        // Enter wciśnięty gdzie indziej w chwili, gdy link otworzył pole, nie był dla niego.
        guard linkedAt.timeIntervalSinceNow < -0.7 else { return }
        staysOpen = false
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // „Zrób to” po planie: ta sama rozmowa, więc model pamięta, co zaplanował.
        if PlanFirst.isGo(text), !model.isAdding, let asked = snapshot.request?.text, snapshot.response == .completed, let task = PlanFirst.task(in: asked) { text = PlanFirst.go(on: task) }
        if let lost = lostRequest, [["tak"], ["yes"]].contains(foldedWords(text)) { text = lost }
        lostRequest = nil
        guard !text.isEmpty else { return }
        voice.cancel()
        speaker.stop()
        guide.stop()
        if let request = Beside.request(in: text) {
            let isStarted = beside.start(prefs.expanded(request))
            model.text = ""
            if model.isAdding { stopAdding() }
            if isStarted { if !model.state.isWorking { close() } } else {
                model.voiceHint = L("Obok pracują już dwa zadania")
            }
            return
        }
        if !model.isAdding, let missing = prefs.missing(in: text) {
            // Zostaje w polu z miejscem na dopisanie: jedno zdanie zamiast osobnego okna.
            model.text = text.trimmingCharacters(in: .whitespaces) + (missing.gaps.count < Gaps.names(in: prefs.expanded(missing.name)).count ? ", " : " ")
            hiding?.cancel()
            return model.state = .answer(request: missing.name, text: L("Dopisz: \(missing.gaps.joined(separator: ", "))"), isError: false, isFinal: true)
        }
        if !model.isAdding, Numbers.asksToShow(text) { return showNumbers() }
        if !model.isAdding, LessonBar.asks(text) { return startLesson() }
        if !model.isAdding, let lesson = shown { return name(lesson, text) }
        if !model.isAdding, let said = keepsForLater(text) {
            model.text = ""
            giveKeyboardBack()
            panel.show(typing: false)
            model.state = .answer(request: text, text: said, isError: false, isFinal: true)
            return hide(after: 4)
        }
        let picture = fragment
        fragment = nil
        if let picture, Fragment.asksToCopy(text) { return copyText(of: picture, request: text) }
        history.removeAll { $0 == text }
        history.append(text)
        model.text = ""
        model.offer = nil
        marks.clear()
        if model.isAdding {
            model.isAdding = false
            giveKeyboardBack()
            if real.steer(prefs.expanded(text)) { return model.state = .working(L("Myślę")) }
        }
        start(text, about: picture)
    }

    // MARK: Raz pokazane

    private let lessonBar = LessonBar()
    /// Pokazane i czeka na nazwę.
    private var shown: Lesson?

    private func startLesson() {
        // Two hands in the same windows would mix their steps.
        guard snapshot.request == nil || snapshot.response != nil else { return NSSound.beep() }
        shown = nil
        model.text = ""
        marks.clear()
        guide.stop()
        snapshot.dismissed = true
        giveKeyboardBack()
        panel.hide()
        lessonBar.start(mayWatch: { [real] _, id in real.liveSettings.blockedApps[id] == nil }) { [weak self] lesson in self?.finish(lesson) }
    }

    private func finish(_ lesson: Lesson) {
        let request = L("Patrz, jak to robię")
        if let problem = lesson.problem {
            panel.show(typing: false)
            return model.state = .answer(request: request, text: problem.words, isError: true, isFinal: true)
        }
        guard lesson.count > 0 else {
            panel.show(typing: false)
            return model.state = .answer(request: request, text: L("Nic nie zapamiętałem: nie było kliknięcia ani wpisanego tekstu."), isError: true, isFinal: true)
        }
        shown = lesson
        if !panel.isKeyWindow { toggle() }
        model.state = .answer(request: request, text: lesson.summary, isError: false, isFinal: true)
    }

    private func name(_ lesson: Lesson, _ text: String) {
        history.append(text)
        model.text = ""
        let kept = real.keep(lesson, as: text)
        if kept.isKept {
            shown = nil
            settings.model.changed()
        }
        model.state = .answer(request: text, text: kept.text, isError: false, isFinal: true)
    }

    /// Potem wystarczy powiedzieć albo wpisać „7”.
    private func showNumbers() {
        model.text = ""
        giveKeyboardBack()
        Task {
            let numbers = await real.numberControls()
            marks.showNumbers(numbers)
            guard !numbers.isEmpty else {
                panel.show(typing: false)
                model.state = .answer(request: L("Pokaż numery"), text: L("Ta aplikacja nie mówi, gdzie ma przyciski. Poproś o kliknięcie słowami."), isError: true, isFinal: true)
                return
            }
            // Pole zostaje gotowe na numer.
            toggle()
            requestDone?()
            requestDone = nil
        }
    }

    private func start(_ text: String, about picture: Data? = nil, isDue: Bool = false, isHelp: Bool = false) {
        // Też wpisane albo o ustawionej porze, nie tylko z przycisku.
        shown = nil
        lessonBar.cancel()
        var text = text
        if foldedWords(text) == foldedWords(Demo.request) {
            text = Demo.request
            do { try Demo.prepare() } catch {
                giveKeyboardBack()
                panel.show(typing: false)
                return model.state = .answer(request: text, text: L("Nie mogę zapisać próbnego pliku w Dokumentach."), isError: true, isFinal: true)
            }
        }
        // Pożyczony mózg miał zgodę tylko na tamto zadanie.
        if !isHelp { returnToOwnBrain() }
        // An offer is about the task before.
        model.offer = nil
        if let command = Everyday.parse(text) ?? (isDue ? Everyday.reminder(text) : nil) { return run(command, text) }
        model.state = .working(L("Czytam okno"))
        giveKeyboardBack()
        panel.show(typing: false)
        // Dopiero tu: to, czego nie dostanie model, zostawiłoby te znaczniki następnemu poleceniu.
        if isDue { real.workBehindNext() }
        if let picture { real.askNext(about: picture) }
        real.replaceRequest(prefs.expanded(text))
    }

    private func run(_ command: Everyday, _ text: String) {
        giveKeyboardBack()
        hiding?.cancel()
        Task {
            let said = await command.run(prefs)
            panel.show(typing: false)
            model.state = .answer(request: text, text: said, isError: false, isFinal: true)
            if case .remind = command {
                if prefs.speaks { speaker.say(said) }
            } else { hide(after: 1.8) }
        }
    }

    /// To, na co Pirx czekał, już się stało. Nie przerywa pracy ani pisania w polu.
    private func tell(_ result: WatchResult) async {
        while snapshot.request != nil && snapshot.response == nil || panel.isKeyWindow || guide.isOn { try? await Task.sleep(for: .seconds(2)) }
        hiding?.cancel()
        marks.clear()
        lostRequest = nil
        NSSound(named: "Glass")?.play()
        if result.goesOn {
            start(result.request + "\n(To, na co trzeba było poczekać, już się stało. Zrób teraz tylko dalszą część i nie czekaj ponownie.)", isDue: true)
        } else {
            panel.show(typing: false)
            model.state = .answer(request: result.request, text: result.text, isError: !result.happened, isFinal: true)
            if prefs.speaks { speaker.say(result.text) }
        }
        staysOpen = true
    }

    /// Polecenia o poleceniach: pora i nazwa. Zwraca, co zrobiono; nil, gdy to zwykłe polecenie.
    private func keepsForLater(_ text: String) -> String? {
        if [["przestan", "pilnowac"], ["stop", "watching"]].contains(foldedWords(text)) { return real.stopWatching() > 0 ? L("Już niczego nie pilnuję.") : L("Niczego teraz nie pilnuję.") }
        if let name = nameToSave(text), let last = history.last(where: { nameToSave($0) == nil }) {
            prefs.saved.removeAll { foldedWords($0.name) == foldedWords(name) }
            prefs.saved.append(SavedRequest(name: name, text: last))
            return L("Zapisane. Następnym razem powiedz albo wpisz samo „\(name)”.")
        }
        switch FolderWatch.parse(text) {
        case .noFolder(let name)?: return L("Nie znam folderu „\(name)”. Podaj całą ścieżkę, na przykład ~/Documents/Faktury.")
        case .watch(let folder, let request)?:
            // Pyta macOS o dostęp teraz, gdy człowiek patrzy, a nie przy pierwszym pliku.
            guard (try? folder.next()) != nil else { return L("macOS nie daje mi zajrzeć do tego folderu. Włącz to w Ustawienia › Prywatność i ochrona › Pliki i foldery › Pirx.") }
            let whole = prefs.expanded(request)
            guard Gaps.names(in: whole).count < 2 else { return L("Nie zapisałem: z pliku wiem tylko, jak się nazywa, a to polecenie ma kilka luk.") }
            prefs.saved.append(SavedRequest(text: whole, folder: folder))
            return L("Zapisane. Ruszy, gdy zobaczę \(folder.words). Znajdziesz to w Konfiguracji, w części Polecenia.")
        case nil: break
        }
        guard let (when, request) = Schedule.parse(text) else { return nil }
        let whole = prefs.expanded(request), gaps = Gaps.names(in: whole)
        guard gaps.isEmpty else { return L("Nie zapisałem: o tej porze nikt nie powie, co wpisać (\(gaps.joined(separator: ", "))). Podaj to od razu, na przykład „\(request) Nowak”.") }
        prefs.saved.append(SavedRequest(text: whole, when: when))
        return L("Zapisane: \(when.words()). Znajdziesz to w Konfiguracji, w części Polecenia.")
    }

    /// Ruszają polecenia, na które przyszła pora. Nie przerywają pracy ani pisania w polu.
    private func startDue() {
        let now = Date()
        guard snapshot.request == nil || snapshot.response != nil, !panel.isKeyWindow, !guide.isOn, !lessonBar.isOn, shown == nil,
            // Z luką nie wiadomo, co wpisać, gdy nikogo nie ma.
            let index = prefs.saved.firstIndex(where: { !$0.text.isEmpty && Gaps.names(in: $0.text).isEmpty && $0.when?.isDue(now) == true })
        else { return startForNewFile() ? () : tellLost(now) }
        var all = prefs.saved
        let request = all[index]
        if request.when?.days == .once { all.remove(at: index) } else { all[index].when?.after = now }
        prefs.saved = all
        marks.clear()
        lostRequest = nil
        start(request.text, isDue: true)
        // Człowiek mógł odejść: odpowiedź czeka, aż ją zobaczy.
        staysOpen = true
    }
    private var staysOpen = false

    /// Jeden nowy plik naraz; następny po skończeniu tego. Bez znanej drogi każdy to praca modelu, więc najwyżej tyle w godzinę.
    private static let mostFilesPerHour = 10
    private var filesByModel: [Date] = []
    private func startForNewFile() -> Bool {
        guard snapshot.request == nil || snapshot.response != nil, !panel.isKeyWindow, !guide.isOn, !lessonBar.isOn, shown == nil else { return false }
        filesByModel.removeAll { $0.timeIntervalSinceNow < -3600 }
        var all = prefs.saved
        for index in all.indices where !all[index].text.isEmpty && Gaps.names(in: all[index].text).count < 2 {
            let recipe = Recipes.shared.recipe(for: all[index].text)
            guard recipe != nil || filesByModel.count < Self.mostFilesPerHour, let file = try? all[index].folder?.next() else { continue }
            all[index].folder?.took(file)
            prefs.saved = all
            if recipe == nil { filesByModel.append(Date()) }
            marks.clear()
            lostRequest = nil
            start(FolderWatch.request(all[index].text, for: file.url, recipe: recipe), isDue: true)
            staysOpen = true
            return true
        }
        return false
    }

    /// Jednorazowe polecenie, którego pora minęła bez Maca, nie znika po cichu.
    private func tellLost(_ now: Date) {
        guard !panel.isVisible, let lost = prefs.saved.first(where: { $0.when?.isLost(now) == true }), let when = lost.when else { return }
        prefs.saved.removeAll { $0.id == lost.id }
        panel.show(typing: false)
        model.state = .answer(request: lost.text, text: L("Nie zrobiłem tego na czas (\(when.words())). Napisz „tak”, jeśli mam to zrobić teraz."), isError: true, isFinal: true)
        lostRequest = lost.text
    }
    private var lostRequest: String?

    /// Człowiek obrysowuje kawałek ekranu, a potem pyta o niego.
    private func askAboutFragment() {
        guard !model.isAdding, !panel.isVisible || model.state.takesText, !isPicking else { return }
        guard CGPreflightScreenCaptureAccess() else {
            DragHelp.shared.askForPictures()
            panel.show(typing: false)
            return model.state = .answer(request: L("Fragment ekranu"), text: L("Do tego Pirx musi widzieć obraz ekranu. Przeciągnij jego ikonę na listę, która się właśnie otworzyła, i zgódź się na ponowne otwarcie Pirxa."), isError: true, isFinal: true)
        }
        close()
        isPicking = true
        Task {
            let picture = await Fragment.pick()
            isPicking = false
            guard let picture else { return }
            toggle()
            model.offer = nil
            fragment = picture
        }
    }
    private var isPicking = false

    private func copyText(of picture: Data, request: String) {
        model.text = ""
        model.state = .working(L("Czytam fragment"))
        giveKeyboardBack()
        panel.show(typing: false)
        Task {
            let slow = Task {
                try await Task.sleep(for: .seconds(3))
                model.state = .working(L("Czytam, pierwszy raz do minuty"))
            }
            let text = await Fragment.text(picture)
            slow.cancel()
            guard panel.isVisible else { return }
            if !text.isEmpty {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
            model.state = .answer(request: request, text: text.isEmpty ? L("Nie widzę tu tekstu.") : L("Skopiowane:\n\(text)"), isError: text.isEmpty, isFinal: true)
        }
    }

    private var requestDone: (() -> Void)?

    /// Do pomiarów: poznaj miejsce na wierzchu, zachowaj mapę i ją wypisz.
    private func calibrateNow() {
        Task {
            try? await Task.sleep(for: .seconds(1))
            guard let front = NSWorkspace.shared.frontmostApplication, let place = real.place(pid: front.processIdentifier) else {
                print(L("brak miejsca"))
                return NSApp.terminate(nil)
            }
            let started = Date()
            await withCheckedContinuation { done in
                requestDone = { done.resume() }
                real.calibrate(place)
            }
            try? await Task.sleep(for: .milliseconds(200))
            print(String(format: "%.1f s | %@", Date().timeIntervalSince(started), place.name))
            if case .keep(let map) = model.offer {
                AppMaps.shared.keep(map)
                print(map.lines.joined(separator: "\n"))
            } else { print("bez mapy: \(snapshot.statusText ?? "-")") }
            fflush(stdout)
            NSApp.terminate(nil)
        }
    }

    private func measure(_ requests: [String]) {
        Task {
            try? await Task.sleep(for: .seconds(argument("--rozgrzewka").flatMap(Double.init) ?? 1))
            for request in requests {
                if LessonBar.asks(request) { return startLesson() }
                let started = Date()
                await withCheckedContinuation { done in
                    requestDone = { done.resume() }
                    submit(request)
                }
                let said = snapshot.statusIsError ? snapshot.statusText : snapshot.proposedAction?.text
                print(String(format: "%.2f s | %d kr. | %@ | %@", Date().timeIntervalSince(started), snapshot.steps.count, request, said ?? "-"))
                fflush(stdout)
                try? await Task.sleep(for: .milliseconds(300))
            }
            if arguments.contains("--zakoncz") { NSApp.terminate(nil) }
        }
    }

    // MARK: Pole

    private func connectBar() {
        model.submit = { [weak self] in self?.submit($0) }
        model.stop = { [weak self] in
            self?.stopAdding()
            self?.session.globalStop()
        }
        model.add = { [weak self] in self?.addMore() }
        model.close = { [weak self] in self?.close() }
        model.resume = { [weak self] in self?.session.resumeLiveRequest() }
        model.confirm = { [weak self] in _ = self?.session.confirmPendingRequest() }
        model.permit = { [weak self] in
            guard let self else { return }
            if consent != nil { answerConsent($0) } else { _ = session.answerPermission($0) }
        }
        model.undo = { [weak self] in
            guard let self else { return }
            model.canUndo = false
            // Cofnięcie jest dla aplikacji pod spodem: najpierw oddaj jej klawiaturę.
            giveKeyboardBack()
            Task {
                try? await Task.sleep(for: .milliseconds(150))
                self.session.undoLastAction()
                self.close()
            }
        }
        model.answerOffer = { [weak self] in self?.answerOffer($0) }
        model.recall = { [weak self] back in self?.recall(back) }
        model.toggleVoice = { [weak self] in self?.toggleVoice() }
        model.textChanged = { [weak self] in self?.voice.textChanged(isEmpty: $0.isEmpty) }
        voice.changed = { [weak self] in self?.model.voice = $0 }
        voice.heard = { [weak self] text, problem in
            guard let self else { return }
            if let text { model.text = model.text.isEmpty ? text : model.text + " " + text }
            model.voiceHint = problem
        }
        voice.finished = { [weak self] in self.map { $0.submit($0.model.text) } }
        RealClickNSView.clicked = { [weak self] in self?.real.reportConfirmingClick($0) }
        RealClickNSView.refused = { [weak self] in self?.real.reportRefusedClick() }
        panel.delegate = self
        panel.escaped = { [weak self] in
            guard let self else { return }
            // Esc zawsze zatrzymuje pracę, także podczas dopowiadania.
            if model.isAdding { return model.stop() }
            real.typingEndedByEscape()
            close()
        }
    }

    /// Pytanie o narzędzie z dodatku czeka tu na odpowiedź.
    private var consent: CheckedContinuation<PermissionAnswer, Never>?

    private func ask(about tool: ToolUse) async -> PermissionAnswer {
        // Dwa narzędzia naraz: drugie pytanie czeka na odpowiedź na pierwsze.
        while consent != nil { try? await Task.sleep(for: .milliseconds(100)) }
        guard snapshot.request != nil, snapshot.response == nil else { return .showOnly }
        model.state = .consent(addOn: tool.addOn, action: tool.action, input: inputWords(tool.input), reads: tool.onlyReads)
        panel.show(typing: false)
        let timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(180))
            if !Task.isCancelled { self?.answerConsent(.showOnly) }
        }
        defer { timeout.cancel() }
        return await withCheckedContinuation { consent = $0 }
    }

    private func answerConsent(_ answer: PermissionAnswer) {
        guard let waiting = consent else { return }
        consent = nil
        model.state = .working(L("Myślę"))
        waiting.resume(returning: answer)
        // A question about a step may have come meanwhile.
        if snapshot.confirming { render() }
    }

    private func render() {
        // Zatrzymane polecenie to odpowiedź „nie”.
        if snapshot.response != nil { answerConsent(.showOnly) }
        guard consent == nil else { return }
        let working = snapshot.request != nil && snapshot.response == nil
        statusItem?.button?.contentTintColor = working ? .controlAccentColor : nil
        guard let state = BarState(snapshot), state != model.state else { return }
        // Skończone albo pyta o zgodę: nie ma już do czego dopowiadać. Zaczęty tekst zostaje.
        if model.isAdding, !state.isWorking {
            model.isAdding = false
            real.releaseSteps()
            if !state.takesText { giveKeyboardBack() }
        }
        let wasDone = model.state.takesText
        model.state = state
        model.canUndo = snapshot.undoOffer != nil && snapshot.response == .completed
        panel.show(typing: false)
        hiding?.cancel()
        if !wasDone, state.takesText { finished(state) }
        if !wasDone, !guide.isOn, !staysOpen, let time = Self.timeOnScreen(state, steps: snapshot.steps.count) { hide(after: time) }
    }

    /// Odpowiedź jest gotowa: przeczytaj ją i, gdy to krok przewodnika, czekaj na człowieka.
    private func finished(_ state: BarState) {
        guard case .answer(let request, let text, let isError, true) = state else { return }
        if guest != nil { Beside.noteFinished() }
        if !isError, let task = PlanFirst.task(in: request) {
            model.offer = .go(task)
            staysOpen = true
        }
        if isError, Beside.slot == nil, let work = real.takeUnfinished(), !helpsOut, let other = prefs.other(than: prefs.brain) {
            model.offer = .other(other, work)
            staysOpen = true
        }
        // Ani „Zatrzymane.”, ani pytanie do człowieka nie jest wynikiem.
        if !isError, snapshot.response == .completed, !text.hasSuffix("?"), let request = snapshot.request, asksForClipboard(request.text) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
        if prefs.speaks, !isError, text != L("Zatrzymane.") {
            speaker.say(text) { [weak self] in if text.hasSuffix("?") { self?.listenForReply() } }
        }
        if let request = snapshot.request, snapshot.response == .completed, Guide.goesOn(snapshot.proposedAction?.text ?? "") {
            guide.wait(for: request.text, places: marks.places)
        } else { guide.stop() }
    }

    /// Po ilu sekundach pole znika samo; nil: czeka na zamknięcie. Potwierdzenie
    /// zrobionej pracy znika, a odpowiedź na pytanie i pytanie do człowieka nie.
    static func timeOnScreen(_ state: BarState, steps: Int) -> Double? {
        guard case .answer(_, let text, false, true) = state else { return nil }
        if [L("Gotowe."), L("Zatrzymane.")].contains(text) { return 2 }
        return steps > 0 && text.count < 160 && !text.contains("?") ? 8 : nil
    }

    private func hide(after seconds: Double) {
        hiding = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            // Pod myszą albo podczas pisania zostaje.
            while !Task.isCancelled, self?.model.isHovered == true { try? await Task.sleep(for: .seconds(1)) }
            guard !Task.isCancelled, let self, !self.panel.isKeyWindow else { return }
            self.close()
        }
    }

    /// Pracuje mózg pożyczony na jedno zadanie.
    private var helpsOut = false
    private func returnToOwnBrain() {
        guard helpsOut else { return }
        (helpsOut, brainKind) = (false, prefs.brain)
        real.brainOwner = prefs.owner(of: prefs.brain)
        brain = prefs.makeBrain(prefs.brain)
        if let brain { real.use(brain) } else { real.usePirxModel() }
    }

    /// Skrót albo kliknięcie w ikonę.
    @objc private func toggle() {
        if model.isAdding { return stopAdding() }
        if panel.isVisible, !model.state.takesText { return addMore() }
        if panel.isVisible, panel.isKeyWindow { return close() }
        hiding?.cancel()
        if !panel.isVisible { model.state = .input }
        // Ready by the time the person has said what to do.
        if let brain { brain.warm() } else { real.warmModel() }
        offerVoice()
        offerMap()
        panel.show(typing: true)
        model.focusRequests += 1
    }

    /// Nowe miejsce pod spodem: propozycja pojawia się, gdy pole już stoi, i niczego nie wstrzymuje.
    private func offerMap() {
        if case .keep = model.offer { return }
        model.offer = nil
        let real = real
        Task.detached { real.readyFront() }
        guard prefs.offersMaps, prefs.brain != .here, prefs.brain.isReady else { return }
        Task {
            guard let place = await Task.detached(operation: { real.placeToLearn() }).value, panel.isVisible, model.state.takesText,
                model.offer == nil else { return }
            AppMaps.shared.noteOffer(place)
            model.offer = .learn(place)
        }
    }

    private func answerOffer(_ yes: Bool) {
        guard let offer = model.offer else { return }
        model.offer = nil
        switch offer {
        case .learn(let place) where yes:
            voice.cancel()
            model.text = ""
            model.state = .working(L("Poznaję: \(place.name)"))
            giveKeyboardBack()
            panel.show(typing: false)
            returnToOwnBrain()
            real.calibrate(place)
        case .go(let task):
            if yes { submit(PlanFirst.go(on: task)) }
        case .learn(let place): AppMaps.shared.decline(place)
        case .other(let kind, let work):
            guard yes, let other = prefs.makeBrain(kind) else { return }
            // Tylko to zadanie: następne polecenie wraca do wybranego mózgu.
            (brain, helpsOut) = (other, true)
            real.brainOwner = prefs.owner(of: kind)
            real.use(other)
            let done = work.done.isEmpty ? "" : " Zrobiono już: " + work.done.suffix(30).joined(separator: "; ") + "."
            start(work.request + Guide.helped + "Zaczął to inny model, któremu skończył się limit.\(done) Sprawdź na ekranie, co jest zrobione, i dokończ, nie powtarzając tego.)", isHelp: true)
        case .keep(let map):
            if yes { AppMaps.shared.keep(map) } else { AppMaps.shared.decline(map.place) }
            close()
        }
        settings.model.changed()
    }

    /// Dopowiedzenie w trakcie pracy: kroki czekają, aż człowiek skończy.
    /// Dopiero wtedy pole bierze klawiaturę, żeby nic w nim nie wylądowało.
    private func addMore(speaking: Bool = false) {
        guard snapshot.request != nil, snapshot.response == nil, model.state.isWorking else { return }
        Task {
            guard await real.holdSteps() else { return }
            guard model.state.isWorking else { return real.releaseSteps() }
            offerVoice()
            model.isAdding = true
            panel.show(typing: true)
            model.focusRequests += 1
            if speaking, key.isDown { startVoice() }
        }
    }

    private func stopAdding() {
        guard model.isAdding else { return }
        voice.cancel()
        model.isAdding = false
        model.text = ""
        giveKeyboardBack()
        real.releaseSteps()
    }

    private func offerVoice() {
        let connector = voice.connector
        model.canListen = connector?.canStart == true
        model.voiceHint = connector?.canStart == true ? nil : connector?.hint
    }

    /// Mikrofon w polu: słuchaj, a za drugim razem skończ.
    private func toggleVoice() {
        if voice.phase == .listening { voice.stop(voice.connector) } else { listen() }
    }

    /// Otwórz pole i uruchom dyktowanie.
    private func listen() {
        if panel.isVisible, !model.isAdding, model.state.isWorking { return addMore(speaking: true) }
        if !panel.isKeyWindow { toggle() }
        startVoice()
    }

    /// Pirx o coś zapytał i skończył mówić: teraz słucha, aż człowiek zamilknie.
    private func listenForReply() {
        guard prefs.listensAfterQuestion, let connector = voice.connector, connector.model != nil, model.state.takesText, panel.isVisible else { return }
        if !panel.isKeyWindow { toggle() }
        voice.start(connector, untilSilence: true)
    }

    private func startVoice() {
        speaker.stop()
        guard panel.isKeyWindow else { return }
        guard let connector = voice.connector else { return model.voiceHint = L("Głos włączysz w Konfiguracji, w części Głos") }
        guard connector.canStart else { return }
        guard connector.isRunning else {
            connector.launch()
            model.voiceHint = L("Włączam \(connector.name), powtórz za chwilę")
            return
        }
        voice.start(connector)
    }

    /// Strzałki w polu: poprzednie i następne polecenie.
    private func recall(_ back: Bool) {
        let at = history.firstIndex(of: model.text) ?? history.count
        let next = back ? at - 1 : at + 1
        if history.indices.contains(next) { model.text = history[next] } else if !back { model.text = "" }
    }

    private func close() {
        hiding?.cancel()
        (lostRequest, shown) = (nil, nil)
        fragment = nil
        speaker.stop()
        guide.stop()
        marks.clear()
        voice.cancel()
        model.offer = nil
        snapshot.dismissed = true
        real.dismissQuestion()
        model.text = ""
        giveKeyboardBack()
        panel.hide()
        if Beside.slot != nil { NSApp.terminate(nil) }
    }

    private func escape() {
        // Wtedy Esc należy do aplikacji, w której jest człowiek; dwa razy z rzędu zatrzymuje sesja.
        if real.isWorkingBehind { return }
        if snapshot.request != nil, snapshot.response == nil { session.globalStop() } else if panel.isVisible { close() }
    }

    private func giveKeyboardBack() {
        guard panel.isKeyWindow else { return }
        panel.giveKeyboardBack()
        real.keyboardReturns()
    }

    /// Kliknięcie obok pustego pola je chowa; zaczęty tekst zostaje.
    func windowDidResignKey(_ notification: Notification) {
        // Kliknął obok: praca nie może czekać bez końca.
        if model.isAdding, model.text.isEmpty, voice.phase == .off { return stopAdding() }
        if model.state == .input, model.text.isEmpty, voice.phase == .off { panel.hide() }
    }

    // MARK: Menu

    /// Planeta i statek z ikony, jednym kolorem; macOS dobiera go do paska.
    private static func sign(_ name: String) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 2.5, y: 2, width: 11, height: 11)).fill()
            NSBezierPath(ovalIn: NSRect(x: 13, y: 12.5, width: 3.6, height: 3.6)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = name
        return image
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.sign(appName)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, to menu: NSMenu, on: Bool = false, value: Any? = nil) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
            item.representedObject = value
            return item
        }
        let open = add(L("Otwórz"), #selector(toggle), to: menu)
        open.keyEquivalent = " "
        open.keyEquivalentModifierMask = prefs.key == .option ? .option : prefs.key == .control ? .control : [.command, .shift]
        if voice.connector?.canStart == true { _ = add(L("Mów (albo przytrzymaj \(prefs.key.held))"), #selector(speakFromMenu), to: menu) }
        _ = add(L("Nowa rozmowa"), #selector(newConversation), to: menu)
        menu.addItem(.separator())

        _ = add(L("Konfiguracja…"), #selector(openSettings), to: menu)
        menu.addItem(.separator())
        menu.addItem(withTitle: L("Zakończ"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func newConversation() {
        session.globalStop()
        brain?.reset()
        if let brain { brain.warm() } else { real.warmModel() }
        close()
        toggle()
    }

    @objc private func speakFromMenu() { toggleVoice() }

    @objc private func openSettings() { settings.show() }

    /// Bez tego menu ⌘V i ⌘A nie działają w polu.
    private func editMenu() -> NSMenu {
        let main = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: L("Edycja"))
        edit.addItem(withTitle: L("Cofnij"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: L("Wytnij"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("Kopiuj"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("Wklej"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("Zaznacz wszystko"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        item.submenu = edit
        main.addItem(NSMenuItem())
        main.addItem(item)
        return main
    }
}

/// Sygnał przychodzi na dowolnym wątku, więc obsługa nie może należeć do głównego.
private func onSignal(_: Int32) {}
