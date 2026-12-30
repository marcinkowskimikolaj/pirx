import AppKit
import PirxCore
import PirxSession
import SwiftUI
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable, Identifiable {
    case start, voice, brain, consent, accounts, places, addOns, requests, about, info

    var id: String { rawValue }
    var title: String {
        switch self {
        case .start: "Start"
        case .voice: L("Głos")
        case .brain: L("Mózg")
        case .consent: L("Zgody")
        case .accounts: L("Konta")
        case .places: L("Miejsca")
        case .addOns: L("Dodatki")
        case .requests: L("Polecenia")
        case .about: L("O Tobie")
        case .info: L("O Pirxie")
        }
    }
    var icon: String {
        switch self {
        case .start: "house"
        case .voice: "mic"
        case .brain: "brain"
        case .consent: "shield-check"
        case .accounts: "key-round"
        case .places: "map"
        case .addOns: "puzzle"
        case .requests: "square-terminal"
        case .about: "user-round"
        case .info: "info"
        }
    }
}

/// To, czego okno nie wie samo: stan zmienia się poza nim, w Ustawieniach macOS.
@MainActor
final class SettingsModel: ObservableObject {
    enum Check: Equatable { case idle, running, works(String), failed(String) }

    @Published var tab = SettingsTab.start
    /// Pierwsze uruchomienie, dopóki ktoś go nie skończy.
    @Published var isSettingUp = false
    @Published var setupStep = SetupStep.access
    /// Od uruchomienia Pirx skończył choć jedno polecenie.
    @Published var hasFinishedOne = false
    @Published var accessibility = false
    @Published var screen = false
    @Published var checks: [BrainKind: Check] = [:]
    /// Rośnie po każdej zmianie ustawień, żeby okno pokazało nową.
    @Published private(set) var version = 0
    let prefs: Prefs
    let live: LiveSettings
    let voice: VoiceInput
    let permissions = Permissions()
    var setPolicy: (ActingPolicy) -> Void = { _ in }
    /// Otwiera pole, z gotowym tekstem albo puste.
    /// Człowiek pokazuje pracę, a Pirx ją zapamiętuje.
    var teach: () -> Void = {}
    /// Pokaz na próbnym pliku; zwraca, co stanęło na drodze.
    var showDemo: () -> String? = { nil }
    var tryIt: (String) -> Void = { _ in }
    /// Usuwa dziennik kroków i polecenia pod strzałką w górę.
    var clearHistory: () -> Void = {}
    /// Otwarte aplikacje i strony, których Pirx jeszcze nie zna, i poznanie jednej z nich.
    var placesToLearn: @Sendable () -> [(place: AppPlace, pid: pid_t)] = { [] }
    var learn: (AppPlace, pid_t) -> Void = { _, _ in }
    /// Skrót zajęła inna aplikacja.
    @Published var isShortcutTaken = false
    /// Otwórz ustawienia własnego modelu, chociaż myśli inny.
    @Published var showsOwnModel = false
    @Published var connectorsProblem = ""
    private var checking: (any Brain)?

    init(prefs: Prefs, live: LiveSettings, voice: VoiceInput) {
        (self.prefs, self.live, self.voice) = (prefs, live, voice)
        refresh()
    }

    func refresh() {
        let now = permissions.snapshot()
        if accessibility != now.accessibility { accessibility = now.accessibility }
        if screen != now.screenRecording { screen = now.screenRecording }
        // Doinstalowany w trakcie ma się pojawić sam.
        let now_ = Set(BrainKind.allCases.filter(\.isReady))
        if ready != now_ { ready = now_ }
    }

    /// Modele, które można zapytać. Sprawdzane raz na sekundę, nie przy każdym rysowaniu okna.
    @Published private(set) var ready = Set(BrainKind.allCases.filter(\.isReady))

    /// Wybór od razu dostaje próbne pytanie: „zainstalowany” to jeszcze nie „zalogowany”.
    func use(_ kind: BrainKind) {
        prefs.brain = kind
        changed()
        refresh()
        if ready.contains(kind) { check(kind) }
    }

    /// macOS odpowiada na to pytanie nawet pół sekundy, więc zadajemy je w tle i raz.
    @Published private(set) var startsAtLogin = false
    func askStartsAtLogin() {
        Task { startsAtLogin = await Task.detached { LoginItem.status == .on }.value }
    }
    func setStartsAtLogin(_ on: Bool) {
        startsAtLogin = on
        Task {
            let status = await Task.detached { () -> LoginItem.Status in
                do { try LoginItem.set(on) } catch { return .needsApproval }
                return LoginItem.status
            }.value
            if status == .needsApproval { LoginItem.openSystemSettings() }
            startsAtLogin = status == .on
        }
    }

    func changed() { version += 1 }

    /// Które programy mają już Pirxa.
    @Published private(set) var agentStates: [AgentClient: AgentConnection] = [:]
    func refreshAgents() async {
        let path = Bundle.main.executablePath ?? ""
        agentStates = await Task.detached { Dictionary(uniqueKeysWithValues: AgentClient.allCases.map { ($0, AgentInstaller().state(of: $0, executable: path)) }) }.value
    }

    func binding<T>(_ get: @escaping () -> T, _ set: @escaping (T) -> Void) -> Binding<T> {
        Binding { get() } set: { [weak self] in
            set($0)
            self?.changed()
        }
    }

    enum Trial: Equatable { case idle, listening, writing, heard(String), failed(String) }
    @Published var trial = Trial.idle
    private let recorder = Recorder()

    /// Próba mikrofonu i modelu: powiedz coś, a tu pojawi się tekst.
    func tryVoice(_ speech: SpeechModel) {
        if trial == .listening {
            trial = .writing
            let sound = recorder.stop()
            Task {
                let text = try? await SpeechEngine.shared.text(of: sound, speech)
                trial = text.map { $0.isEmpty ? .failed(L("Nic nie słyszę. Sprawdź mikrofon.")) : .heard($0) } ?? .failed(L("Nie udało się przepisać."))
            }
        } else if trial != .writing {
            trial = .listening
            Task {
                Task { try? await SpeechEngine.shared.load(speech) }
                do { try await recorder.start() } catch { trial = .failed(L("Pirx nie ma dostępu do mikrofonu. Włącz go w Ustawieniach systemowych.")) }
            }
        }
    }

    @Published var isListing = false

    /// Zapytaj Claude Code, co jest podłączone na koncie. Trwa kilka sekund.
    func listConnectors() {
        guard !isListing else { return }
        guard let claude = ClaudeBrain.findClaude() else { return connectorsProblem = L("Najpierw zainstaluj Claude Code i zaloguj się") }
        isListing = true
        Task {
            let found = await AddOns.connectors(claude: claude)
            if !found.isEmpty { prefs.knownConnectors = found }
            connectorsProblem = found.isEmpty ? L("Na koncie Claude nie ma podłączonych usług. Dodasz je na claude.ai, w ustawieniach") : ""
            isListing = false
            changed()
        }
    }

    /// Model Pirxa: wczytaj go i zmierz czas.
    var loadHere: () async -> String? = { nil }
    private func checkHere() {
        let began = Date()
        Task {
            let problem = await loadHere()
            checks[.here] = problem.map { .failed($0) } ?? .works(L("Wczytany w \(String(format: "%.1f", Date().timeIntervalSince(began))) s"))
        }
    }

    /// Zadaj mózgowi jedno pytanie i zmierz czas.
    func check(_ kind: BrainKind) {
        guard checks[kind] != .running else { return }
        checks[kind] = .running
        let socket = FileManager.default.temporaryDirectory.appendingPathComponent("sf-\(UUID().uuidString.prefix(6))")
        guard let brain = prefs.makeBrain(kind, socket: socket) else { return checkHere() }
        checking = brain
        let began = Date()
        brain.ask("Odpowiedz jednym słowem: działa") { [weak self] event in
            Task { @MainActor in
                switch event {
                case .text, .using: return
                case .done: self?.checks[kind] = .works(L("Odpowiedział w \(String(format: "%.1f", Date().timeIntervalSince(began))) s"))
                case .failed(let why), .ranOut(let why): self?.checks[kind] = .failed(why)
                case .used: break
                }
                brain.reset()
                self?.checking = nil
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        if model.isSettingUp {
            SetupView(model: model) {
                Prefs.isSetUp = true
                model.isSettingUp = false
            }
        } else { pages }
    }

    private var pages: some View {
        HStack(spacing: 0) {
            Sidebar(model: model)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch model.tab {
                        case .start: StartPage(model: model)
                        case .voice: VoicePage(model: model, store: .shared)
                        case .brain: BrainPage(model: model)
                        case .consent: ConsentPage(model: model)
                        case .places: PlacesPage(model: model)
                        case .accounts: AccountsPage(model: model)
                        case .addOns: AddOnsPage(model: model)
                        case .requests: RequestsPage(model: model)
                        case .about: AboutPage(model: model)
                        case .info: InfoPage(model: model)
                        }
                    }
                    .padding(32).frame(maxWidth: 824, alignment: .leading).frame(maxWidth: .infinity)
                }
                .id(model.tab)
            }
            .background(Look.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: Look.ink.opacity(0.07), radius: 2, y: 1)
            .padding(.vertical, 8).padding(.trailing, 8)
        }
        .font(Look.sans(13)).foregroundStyle(Look.ink).tint(Look.primary).background(Look.back)
        .frame(minWidth: 860, minHeight: 560).ignoresSafeArea()
        // Zgody włącza się w Ustawieniach macOS; stan ma się zmienić tutaj sam.
        .task {
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

private struct Sidebar: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject private var updater = Updater.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: Look.appIcon).resizable().frame(width: 27, height: 27)
                Text("Pirx").font(Look.sans(17, .semibold)).foregroundStyle(Look.ink)
            }
            .padding(.horizontal, 8).padding(.bottom, 16)
            ForEach([SettingsTab.start, .voice, .brain, .consent, .accounts]) { item($0) }
            Text(L("Rozszerzenia")).font(Look.sans(12, .medium)).foregroundStyle(Look.muted).padding(.horizontal, 8).padding(.top, 20).padding(.bottom, 4)
            ForEach([SettingsTab.places, .addOns, .requests, .about, .info]) { item($0) }
            Spacer(minLength: 16)
            access
        }
        .padding(.horizontal, 12).padding(.top, 48).padding(.bottom, 12).frame(width: 218)
    }

    private func item(_ tab: SettingsTab) -> some View {
        let isOn = model.tab == tab
        return Button { model.tab = tab } label: {
            HStack(spacing: 8) {
                Icon(name: tab.icon)
                Text(tab.title).font(Look.sans(13, isOn ? .medium : .regular))
                Spacer()
                if tab == .info, updater.hasNew { Pill(text: L("Nowa wersja"), tone: .accent, hasDot: false) }
                let new = tab == .places ? AppHints.shared.all.filter { !$0.isKept }.count : 0
                if new > 0 { Pill(text: "\(new)", tone: .accent, hasDot: false).accessibilityLabel(L("\(new) do przejrzenia")) }
            }
            .foregroundStyle(isOn ? Look.ink : Look.nav).padding(.horizontal, 8).frame(height: 34)
            .background {
                if isOn { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white).shadow(color: Look.ink.opacity(0.08), radius: 1, y: 1) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Uprawnienia macOS: jedna linia, gdy wszystko działa, i to, czego brakuje, gdy nie.
    @ViewBuilder private var access: some View {
        if model.accessibility {
            Button { model.tab = .consent } label: {
                HStack(spacing: 8) {
                    Circle().fill(Color(hex: 0x2E8B57)).frame(width: 8, height: 8)
                    Text(L("Gotowy do pracy")).font(Look.sans(12, .medium)).foregroundStyle(Look.muted)
                }
                .padding(.horizontal, 12).frame(height: 32).contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(L("Dostęp do Maca jest włączony"))
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("Dostęp do Maca")).font(Look.sans(12, .medium)).foregroundStyle(Look.muted).padding(.bottom, 4)
                row("mouse-pointer-click", Color(hex: 0x151838), L("Sterowanie"), model.accessibility)
                row("eye", Color(hex: 0x4572F2), L("Obraz okna"), model.screen)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: Look.ink.opacity(0.05), radius: 1, y: 1)
        }
    }

    private func row(_ icon: String, _ color: Color, _ name: String, _ isOn: Bool) -> some View {
        Button { model.tab = .consent } label: {
            HStack(spacing: 8) {
                Icon(name: icon, size: 12).foregroundStyle(.white).frame(width: 22, height: 22).background(color, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                Text(name).font(Look.sans(13))
                Spacer()
                Text(isOn ? L("tak") : L("brak")).font(Look.mono(12)).foregroundStyle(isOn ? Color(hex: 0x24603A) : Color(hex: 0xB42318))
            }
            .frame(height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Tytuł strony i pod nim fakt.
struct PageTitle: View {
    var title: String
    var fact: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Look.sans(26, .semibold)).kerning(-0.25).accessibilityAddTraits(.isHeader)
            Text(fact).font(Look.sans(13)).foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }
}

// MARK: Start

private struct StartPage: View {
    @ObservedObject var model: SettingsModel
    @State private var recent: [Recent] = Recent.sample
    /// Wiersz z rozwiniętymi krokami.
    @State private var opened: UUID? = Recent.sample.first?.id

    var body: some View {
        let brain = model.prefs.brain, voice = model.voice.connector, granted = model.live.allowedApps.count
        PageTitle(title: L("Co mam zrobić?"), fact: voice?.canStart == true ? L("W dowolnej aplikacji naciśnij \(model.prefs.key.name) i napisz, albo przytrzymaj i mów") : L("W dowolnej aplikacji naciśnij \(model.prefs.key.name) i napisz"))
        problems(brain)
        if model.accessibility, model.ready.contains(brain) { ask }
        Card(L("Jak pracuje")) {
            Row(logo: .svg("brain"), name: L("Mózg"), detail: brain == .own ? L("Własny model: \(model.prefs.model(.own))") : brain == .here ? L("Model Pirxa, na tym Macu") : "\(brain.name), \(brain.modelName(model.prefs.model(brain))), internet \(model.prefs.searchesWeb ? L("włączony") : L("wyłączony"))", isFirst: true) {
                Button(L("Zmień")) { model.tab = .brain }.buttonStyle(.pirxQuiet).accessibilityLabel(L("Zmień mózg"))
            }
            Row(logo: .svg("mic"), name: L("Głos"), detail: voice.map { $0.name + ($0.model == nil ? L(", osobny program") : L(", na tym Macu")) } ?? L("Wyłączony, tylko pisanie")) {
                Button(L("Zmień")) { model.tab = .voice }.buttonStyle(.pirxQuiet).accessibilityLabel(L("Zmień głos"))
            }
            Row(logo: .svg("shield-check"), name: L("Zgody"), detail: (model.live.policy == .always ? L("Działa bez pytania") : L("Pyta w nowych aplikacjach")) + L(", \(granted) \(polishCount(granted, L("aplikacja"), L("aplikacje"), L("aplikacji"))) ze zgodą")) {
                Button(L("Zmień")) { model.tab = .consent }.buttonStyle(.pirxQuiet).accessibilityLabel(L("Zmień zgody"))
            }
            let joined = AgentClient.allCases.filter { model.agentStates[$0] == .added }
            Row(logo: .svg("square-terminal"), name: L("Claude Code i Codex"), detail: joined.isEmpty ? L("W trakcie rozmowy mogą klikać na Twoim Macu") : L("Połączone: \(joined.map(\.name).joined(separator: ", "))")) {
                Button(joined.isEmpty ? L("Połącz") : L("Zmień")) { model.tab = .addOns }.buttonStyle(.pirxQuiet).accessibilityLabel("\(joined.isEmpty ? L("Połącz") : L("Zmień")): \(L("Claude Code i Codex"))")
            }
        }
        .task { await model.refreshAgents() }
        if !recent.isEmpty { Card(title: L("Ostatnio zrobione"), detail: L("Zapisane tylko na tym Macu"), trailing: {
            Button(L("Wyczyść")) { model.clearHistory(); recent = [] }.buttonStyle(.pirxQuiet).accessibilityLabel(L("Wyczyść historię poleceń"))
        }) {
            do {
                HStack(spacing: 0) {
                    Text(L("Polecenie")).frame(maxWidth: .infinity, alignment: .leading)
                    Text(L("Aplikacja")).frame(width: 130, alignment: .leading)
                    Text(L("Wynik")).frame(width: 110, alignment: .leading)
                    Text(L("Kiedy")).frame(width: 124, alignment: .trailing)
                }
                .font(Look.sans(12)).foregroundStyle(Look.muted).padding(.horizontal, 12).frame(height: 32)
                .background(Look.strip, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).padding(.horizontal, 8)
            }
            ForEach(Array(recent.enumerated()), id: \.element.id) { index, item in
                if index > 0 { RowLine().padding(.horizontal, 20) }
                HStack(spacing: 0) {
                    Button { opened = opened == item.id ? nil : item.id } label: {
                        Icon(name: "chevron-right", size: 14).rotationEffect(.degrees(opened == item.id ? 90 : 0)).frame(width: 24, height: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).disabled(item.steps.isEmpty && item.sent == nil).opacity(item.steps.isEmpty && item.sent == nil ? 0 : 1)
                    .accessibilityLabel(L("Pokaż kroki: \(item.request)")).accessibilityValue(opened == item.id ? L("Rozwinięte") : L("Zwinięte"))
                    // Praca sesji nie ma polecenia, które można by powtórzyć.
                    Button { if item.isSession { opened = opened == item.id ? nil : item.id } else { model.tryIt(item.request) } } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.request).font(Look.sans(13, .medium)).lineLimit(1)
                            if let use = item.useWords { Text(use).font(Look.sans(11)).foregroundStyle(Look.muted).lineLimit(1) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help(item.isSession ? L("Pokaż kroki: \(item.request)") : L("Wstaw do pola: \(item.request)")).padding(.trailing, 16)
                    Text(item.app).foregroundStyle(Look.muted).lineLimit(1).padding(.trailing, 8).frame(width: 130, alignment: .leading)
                    Pill(text: item.outcome.name, tone: item.outcome.tone).frame(width: 110, alignment: .leading)
                    Text(item.when).lineLimit(1).font(Look.mono(12)).foregroundStyle(Look.muted).frame(width: 124, alignment: .trailing)
                }
                .padding(.horizontal, 20).frame(height: 44)
                if opened == item.id {
                    VStack(alignment: .leading, spacing: 6) {
                        if let sent = item.sentWords {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Icon(name: "shield-check", size: 13).foregroundStyle(Look.muted)
                                Text(sent).font(Look.sans(12, .medium)).foregroundStyle(Look.ink).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                            }
                        }
                        ForEach(Array(item.steps.enumerated()), id: \.offset) { _, step in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(step.time).font(Look.mono(11)).foregroundStyle(Look.muted)
                                Text(step.words).font(Look.sans(12)).foregroundStyle(step.isDone ? Look.ink : Look.muted).lineLimit(1).truncationMode(.middle)
                                if !step.isDone { Text(L("nie wyszło")).font(Look.sans(12)).foregroundStyle(Look.muted) }
                            }
                        }
                    }
                    .padding(.leading, 44).padding(.trailing, 20).padding(.bottom, 12).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        }
        if model.isShortcutTaken { Text(L("Skrót \(model.prefs.key.name) zajęła inna aplikacja. Wybierz niżej inny")).font(Look.sans(13)).foregroundStyle(Color(hex: 0xB42318)) }
        Card(L("Możesz też powiedzieć"), L("Albo napisać, w dowolnej chwili")) {
            said(L("Codziennie o 8 streść moją pocztę"), L("Zrobi to sam o tej porze"), true)
            said(L("Daj znać, gdy pobieranie się skończy"), L("Pilnuje w tle i powie, gdy to się stanie"))
            said(L("Osobno: znajdź hotel w Rzymie"), L("Zacznie drugie zadanie obok tego, które trwa"))
            said(L("Zapisz to jako Raport"), L("Potem wystarczy „Raport”, a znana droga idzie bez modelu"))
            said(L("Patrz, jak to robię"), L("Zapamięta to, co klikniesz i wpiszesz, i powtórzy sam"))
        }
        Card(title: L("Skróty"), trailing: {
            Segments(options: KeyChoice.allCases.map { ($0, $0.name) }, selection: model.binding({ model.prefs.key }, { model.prefs.key = $0 }))
        }) {
            key(L("krótko"), L("Otwiera pole do pisania"), true)
            key(L("przytrzymany"), L("Słucha, dopóki trzymasz"), false)
            Row(name: L("Pyta o obrysowany fragment ekranu")) { Keys(text: model.prefs.key.fragment.name) }
            key(L("w trakcie pracy"), L("Dopowiadasz albo zmieniasz polecenie"), false)
            Row(name: L("Zatrzymuje pracę i zamyka odpowiedź")) { Keys(text: "Esc") }
            Row(name: L("Pracuje dalej w tle"), detail: L("Gdy przejdziesz do innej aplikacji. Wtedy zatrzymujesz go, naciskając Esc dwa razy")) {
                Toggle(L("Pracuje dalej w tle"), isOn: model.binding({ model.prefs.worksBehind }, { model.prefs.worksBehind = $0 })).toggleStyle(PirxSwitch())
            }
            Row(name: L("Uruchamia się przy logowaniu")) {
                Toggle(L("Uruchamia się przy logowaniu"), isOn: Binding { model.startsAtLogin } set: { model.setStartsAtLogin($0) }).toggleStyle(PirxSwitch())
            }
        }
        .task {
            model.askStartsAtLogin()
            if Recent.sample.isEmpty { recent = await Task.detached { Recent.load() }.value }
        }
    }

    /// To samo pole, które otwiera skrót, i kilka poleceń na początek.
    private var ask: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { model.tryIt("") } label: {
                HStack {
                    Text(L("Napisz polecenie")).font(Look.sans(15)).foregroundStyle(Look.muted)
                    Spacer()
                    Keys(text: model.prefs.key.name)
                }
                .padding(.horizontal, 16).frame(height: 48).background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Look.borderStrong)).shadow(color: Look.ink.opacity(0.06), radius: 4, y: 2).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                ForEach([L("Streść to, co mam na ekranie"), L("Ułóż to okno po lewej"), L("Za 10 minut przypomnij mi o herbacie")], id: \.self) { text in
                    Button(text) { model.tryIt(text) }.buttonStyle(.pirx)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func said(_ text: String, _ what: String, _ isFirst: Bool = false) -> some View {
        Row(name: L("„\(text)”"), detail: what, isFirst: isFirst) { Button(L("Wstaw")) { model.tryIt(text) }.buttonStyle(.pirx).accessibilityLabel(L("Wstaw do pola: \(text)")) }
    }

    private func key(_ how: String, _ what: String, _ isFirst: Bool) -> some View {
        Row(name: what, isFirst: isFirst) { HStack(spacing: 8) { Text(how).font(Look.sans(12)).foregroundStyle(Look.muted); Keys(text: model.prefs.key.name) } }
    }

    @ViewBuilder private func problems(_ brain: BrainKind) -> some View {
        if !model.accessibility || !model.ready.contains(brain) {
            Card(L("Do zrobienia")) {
                if !model.accessibility {
                    Row(name: L("Włącz Pirxa w Dostępności"), detail: L("Ustawienia macOS › Prywatność i ochrona › Dostępność"), isFirst: true) {
                        Button(L("Otwórz")) { Task { await model.permissions.requestAccessibility() } }.buttonStyle(.pirxMain)
                    }
                }
                if !model.ready.contains(brain) {
                    if brain == .here {
                        Row(name: L("Pobierz model Pirxa"), detail: L("Albo wybierz inny mózg"), isFirst: model.accessibility) {
                            Button(L("Otwórz")) { model.tab = .brain }.buttonStyle(.pirxMain)
                        }
                    } else if brain == .own {
                        Row(name: L("Dokończ własny model"), detail: L("Wpisz adres i nazwę modelu"), isFirst: model.accessibility) {
                            Button(L("Uzupełnij")) { model.tab = .brain }.buttonStyle(.pirxMain)
                        }
                    } else {
                        Row(name: L("Zainstaluj \(brain.name)"), detail: L("Potem zaloguj się w Terminalu poleceniem „\(brain.login)”"), isFirst: model.accessibility) {
                        Button(L("Instrukcja")) { NSWorkspace.shared.open(brain.install) }.buttonStyle(.pirxMain)
                    }
                    }
                }
            }
        }
    }
}

func polishCount(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    n == 1 ? one : (2...4).contains(n % 10) && !(12...14).contains(n % 100) ? few : many
}

/// Polecenie z historii kroków: kilka wpisów o tej samej treści to jedno polecenie.
struct Recent: Identifiable {
    /// Tylko do obrazków w dokumentacji; pierwszy jest rozwinięty.
    @MainActor static var sample: [Recent] = []
    enum Outcome {
        case done, stopped, failed
        var name: String { switch self { case .done: L("Zrobione"); case .stopped: L("Zatrzymane"); case .failed: L("Nie wyszło") } }
        var tone: Pill.Tone { switch self { case .done: .good; case .stopped: .plain; case .failed: .bad } }
    }
    struct Step { var words: String, time: String, isDone: Bool }
    var id = UUID()
    var request: String, app: String, outcome: Outcome, date: Date
    /// Od pierwszego; najwyżej 40 ostatnich.
    var steps: [Step] = []
    /// Praca Claude Code, Codexa albo aplikacji Claude, a nie polecenie z pola.
    var isSession = false
    var use: BrainUse?
    var sent: SentAway?

    /// Co i do kogo wyszło z Maca przy tym zadaniu.
    var sentWords: String? {
        guard let sent else { return nil }
        guard !sent.to.isEmpty else { return L("Żaden model nie dostał treści") }
        let text = sent.from.isEmpty ? L("Do: \(sent.to). Samo polecenie") : L("Do: \(sent.to). Treść: \(sent.from.joined(separator: ", "))")
        return sent.pictures == 0 ? text : text + L(". Obrazy okien: \(sent.pictures)")
    }

    /// „18 tys. tokenów”; przy sesji to tylko odpowiedzi, które od Pirxa dostała.
    var useWords: String? {
        guard let use, use.tokens > 0 else { return nil }
        let count = use.tokens < 1000 ? "\(use.tokens)" : L("\(Int((Double(use.tokens) / 1000).rounded())) tys.")
        if isSession { return L("ok. \(count) tokenów w odpowiedziach dla sesji") }
        let cached = use.cached * 100 / use.tokens
        return cached < 1 ? L("\(count) tokenów") : L("\(count) tokenów, w tym \(cached)% tańszych")
    }

    var when: String {
        let time = date.formatted(.dateTime.hour().minute())
        return Calendar.current.isDateInToday(date) ? L("dziś \(time)") : Calendar.current.isDateInYesterday(date) ? L("wczoraj \(time)")
            : date.formatted(.dateTime.day().month(.twoDigits)) + " " + time
    }

    static func load(_ entries: [ActionLogEntry] = ActionLog.shared.entries(), limit: Int = 8) -> [Recent] {
        var all: [Recent] = [], oldest = Date.distantFuture
        for entry in entries.reversed() where !entry.request.isEmpty {
            // Najnowszy wpis mówi, jak się skończyło; starsze to wcześniejsze kroki. Dłuższa przerwa zaczyna nową pracę.
            let isUse = entry.action == BrainUse.action
            if let last = all.last, last.request == entry.request, oldest.timeIntervalSince(entry.timestamp) < 600, !isUse || last.use == nil {
                if isUse { (all[all.count - 1].use, all[all.count - 1].sent) = (entry.target.flatMap(BrainUse.init(line:)), entry.sent) } else if last.steps.count < 40 { all[all.count - 1].steps.insert(step(entry), at: 0) }
                if last.app.isEmpty, let app = entry.app { all[all.count - 1].app = app }
            } else {
                guard all.count < limit else { break }
                let outcome: Outcome = entry.result.hasPrefix("done") ? .done : entry.result.hasPrefix("failed") ? .failed : .stopped
                // Sesje z terminala piszą pod swoją nazwą, na przykład „Claude Code · folder”.
                let isSession = entry.request.contains(" · ") || AgentClient.allCases.contains { $0.name == entry.request }
                all.append(Recent(request: entry.request, app: entry.app ?? "", outcome: outcome, date: entry.timestamp, steps: isUse ? [] : [step(entry)], isSession: isSession, use: isUse ? entry.target.flatMap(BrainUse.init(line:)) : nil, sent: entry.sent))
            }
            oldest = entry.timestamp
        }
        return all
    }

    /// Jeden wpis dziennika po ludzku. Wpisywanego tekstu tu nie ma, tylko pole.
    private static func step(_ entry: ActionLogEntry) -> Step {
        let what = entry.target ?? "", app = entry.app ?? ""
        let words = switch entry.action.prefix(while: { $0.isLetter }).lowercased() {
        case "click": L("Klikam „\(what)”")
        case "type": what.isEmpty ? L("Wpisuję tekst") : L("Wpisuję w „\(what)”")
        case "press": L("Naciskam \(what)")
        case "set": L("Ustawiam \(what)")
        case "open": L("Otwieram \(what.isEmpty ? app : what)")
        case "scroll": L("Przewijam")
        case "drag": L("Przeciągam w „\(what)”")
        case "script": L("Skrypt: \(app)")
        case "file": L("Plik „\(what)”")
        case "stop", "pause": L("Zatrzymane")
        case "undo": L("Cofam")
        default: what.isEmpty ? app : what
        }
        return Step(words: words + (entry.confirmed == nil ? "" : L(", za Twoją zgodą")), time: entry.timestamp.formatted(.dateTime.hour().minute().second()), isDone: !entry.result.hasPrefix("failed"))
    }
}

// MARK: Głos

struct VoicePage: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject var store: SpeechStore
    /// W pierwszym uruchomieniu tytuł ma krok, nie strona.
    var isEmbedded = false
    @State private var draft: VoiceConnector?
    @State private var words = ""

    var body: some View {
        let chosen = model.voice.connector
        if !isEmbedded { PageTitle(title: L("Głos"), fact: chosen == nil ? L("Wyłączony, polecenia tylko wpisujesz") : chosen?.canStart == false ? L("Naciśnij \(model.prefs.key.name) i mów skrótem swojego programu") : L("Przytrzymaj \(model.prefs.key.held) i mów")) }
        if let speech = chosen?.model { trial(speech) }
        Card(L("Modele na tym Macu"), L("Działają bez internetu i bez konta")) {
            ForEach(SpeechModel.allCases) { speech in modelRow(speech, chosen?.id == speech.id) }
        }
        Card(title: L("Programy"), detail: L("Pirx otwiera pole, a tekst wpisuje program"), trailing: {
            if draft == nil { Button { choose() } label: { ButtonText(text: L("Dodaj"), icon: "plus") }.buttonStyle(.pirx) }
        }) {
            if draft != nil { newProgram }
            ForEach(Array(VoiceConnector.available().filter { $0.model == nil }.enumerated()), id: \.element.id) { index, program in
                Row(logo: .app(program.bundleId), name: program.name, detail: program.start == nil ? program.hint ?? L("Mówisz jego skrótem, gdy pole jest otwarte") : L("Włącza się razem z polem"), isFirst: index == 0) {
                    if VoiceConnector.own().contains(where: { $0.id == program.id }) {
                        Button(L("Usuń")) {
                            try? VoiceConnector.remove(program.id)
                            model.changed()
                        }
                        .buttonStyle(.pirx)
                    }
                    use(chosen?.id == program.id) { pick(program) }
                }
            }
        }
        Card(L("Po podyktowaniu")) {
            Row(name: L("Zaczyna od razu"), detail: L("Wyłączone: najpierw czytasz tekst i wciskasz Enter"), isFirst: true) {
                Toggle(L("Zaczyna od razu"), isOn: model.binding({ model.voice.sendsAtOnce }, { model.voice.sendsAtOnce = $0 }))
                    .toggleStyle(PirxSwitch())
            }
            Row(name: L("Czyta odpowiedzi na głos"), detail: L("Bez internetu. Lepsze głosy: Ustawienia macOS › Dostępność")) {
                Toggle(L("Czyta odpowiedzi na głos"), isOn: model.binding({ model.prefs.speaks }, { model.prefs.speaks = $0 })).toggleStyle(PirxSwitch())
            }
            if model.prefs.speaks {
                Row(name: L("Słucha po swoim pytaniu"), detail: L("Sam włącza mikrofon i kończy, gdy zamilkniesz. Potrzebny model mowy na tym Macu")) {
                    Toggle(L("Słucha po swoim pytaniu"), isOn: model.binding({ model.prefs.listensAfterQuestion }, { model.prefs.listensAfterQuestion = $0 })).toggleStyle(PirxSwitch())
                }
            }
            Row(name: L("Bez głosu"), detail: L("Polecenia tylko wpisujesz")) { use(chosen == nil) { pick(nil) } }
        }
        .onAppear { store.ready = { pick(VoiceConnector(id: $0.id, name: $0.name, bundleId: "")) } }
        if !isEmbedded {
            Card(L("Źle słyszane słowa"), L("Jedno w wierszu: usłyszane = właściwe. Pirx podmienia je w poleceniach")) {
                Field(label: L("Źle słyszane słowa"), prompt: L("klod = Claude"), text: $words, lines: 3...10).padding(.horizontal, 20).padding(.bottom, 16)
                    .onAppear { words = CustomWords.written }
                    .onChange(of: words) { if words != CustomWords.written { CustomWords.written = words } }
            }
        }
    }

    private func pick(_ connector: VoiceConnector?) {
        model.voice.connector = connector
        model.trial = .idle
        model.changed()
    }

    @ViewBuilder private func use(_ isChosen: Bool, _ choose: @escaping () -> Void) -> some View {
        if isChosen { Pill(text: L("Używany"), tone: .good) } else { Button(L("Użyj"), action: choose).buttonStyle(.pirx) }
    }

    private func modelRow(_ speech: SpeechModel, _ isChosen: Bool) -> some View {
        VStack(spacing: 0) {
            Row(logo: .svg(speech.logo), name: speech.name, detail: detail(speech), isFirst: speech == .parakeet) {
                if speech == .parakeet, !isChosen { Pill(text: L("Polecany"), tone: .accent, hasDot: false) }
                switch store.stages[speech] {
                case .downloading, .preparing: Button(L("Przerwij")) { store.cancel(speech) }.buttonStyle(.pirx)
                default:
                    if speech.isReady {
                        if !isChosen {
                            Button { store.delete(speech) } label: { Icon(name: "trash-2", size: 15) }.buttonStyle(.pirx).accessibilityLabel(L("Usuń \(speech.name) z dysku"))
                        }
                        use(isChosen) { pick(VoiceConnector(id: speech.id, name: speech.name, bundleId: "")) }
                    } else {
                        Button { store.download(speech) } label: { ButtonText(text: "\(speech.megabytes) MB", icon: "download") }.buttonStyle(.pirx)
                            .accessibilityLabel(L("Pobierz \(speech.name), \(speech.megabytes) MB"))
                    }
                }
            }
            if case .downloading(let part) = store.stages[speech] {
                HStack(spacing: 16) {
                    Progress(part: part)
                    Text("\(Int(part * Double(speech.megabytes))) / \(speech.megabytes) MB").font(Look.mono(12)).foregroundStyle(Look.muted)
                }
                .padding(.leading, 65).padding(.trailing, 20).padding(.bottom, 16)
                .accessibilityElement(children: .ignore).accessibilityLabel(L("Pobieranie")).accessibilityValue(L("\(Int(part * 100)) procent"))
            }
        }
    }

    private func detail(_ speech: SpeechModel) -> String {
        switch store.stages[speech] {
        case .preparing: speech == .parakeet ? L("Przygotowuję") : L("Przygotowuję, za pierwszym razem kilka minut")
        case .failed(let why): why
        default: speech.note
        }
    }

    private func trial(_ speech: SpeechModel) -> some View {
        Card(L("Próba"), nil) {
            HStack(spacing: 16) {
                Group {
                    switch model.trial {
                    case .idle: Text(L("Powiedz zdanie i zobacz, co usłyszał \(speech.name)"))
                    case .listening: Text(L("Słucham"))
                    case .writing: Text(L("Przepisuję"))
                    case .heard(let text): Text(L("„\(text)”")).foregroundStyle(Look.ink).textSelection(.enabled)
                    case .failed(let why): Text(why)
                    }
                }
                .foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                Button { model.tryVoice(speech) } label: {
                    ButtonText(text: model.trial == .listening ? L("Gotowe") : L("Mów"), icon: model.trial == .listening ? "check" : "mic")
                }
                .buttonStyle(.pirx).disabled(model.trial == .writing)
            }
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
    }

    private var newProgram: some View {
        let edited = Binding(get: { draft ?? .empty }, set: { draft = $0 })
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Logo(mark: .app(edited.wrappedValue.bundleId))
                Text(edited.wrappedValue.name).fontWeight(.medium)
            }
            Field(label: L("Link, który zaczyna słuchać"), prompt: L("Link, który zaczyna słuchać (opcjonalnie)"), text: link(edited, \.start))
            Field(label: L("Link, który kończy"), prompt: L("Link, który kończy (opcjonalnie)"), text: link(edited, \.stop))
            HStack {
                Button(L("Dodaj")) {
                    if let draft { try? VoiceConnector.add(draft) }
                    draft = nil
                    model.changed()
                }
                .buttonStyle(.pirxMain)
                Button(L("Anuluj")) { draft = nil }.buttonStyle(.pirx)
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 16)
    }

    private func link(_ connector: Binding<VoiceConnector>, _ path: WritableKeyPath<VoiceConnector, URL?>) -> Binding<String> {
        Binding { connector.wrappedValue[keyPath: path]?.absoluteString ?? "" } set: { connector.wrappedValue[keyPath: path] = $0.isEmpty ? nil : URL(string: $0) }
    }

    private func choose() {
        guard let (id, name) = chooseApp(L("Wybierz program do dyktowania, który wpisuje tekst w miejscu kursora.")) else { return }
        draft = VoiceConnector(id: id, name: name, bundleId: id)
    }
}

@MainActor private func chooseApp(_ message: String) -> (id: String, name: String)? {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    panel.allowedContentTypes = [.application]
    panel.message = message
    guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return nil }
    return (id, url.deletingPathExtension().lastPathComponent)
}

// MARK: Mózg

struct BrainPage: View {
    @ObservedObject var model: SettingsModel
    var isEmbedded = false

    var body: some View {
        let brain = model.prefs.brain, isChosen = !isEmbedded || model.prefs.hasChosenBrain
        if !isEmbedded { PageTitle(title: L("Mózg"), fact: brain == .here ? L("Polecenie i treść okna nie opuszczają tego Maca") : L("Dostaje polecenie i treść okna na wierzchu\(brain == .own ? "" : L(", na Twoim koncie \(brain.name)"))")) }
        Card(isEmbedded ? L("Modele") : L("Kto myśli"), L("Claude i Codex używają Twojego logowania i limitu")) {
            ForEach(BrainKind.allCases) { kind in
                Row(logo: .svg(kind.logo), name: kind.name, detail: detail(kind), isFirst: kind == .claude) {
                    if kind == .here, !HereModel.isInstalled { HereDownload(model: model) } else if kind == .own && !model.ready.contains(kind) {
                        if kind == brain, isChosen { Pill(text: L("Do uzupełnienia"), tone: .bad) } else {
                            Button(L("Ustaw")) { model.use(kind) }.buttonStyle(.pirx)
                        }
                    } else if !model.ready.contains(kind) {
                        Button { NSWorkspace.shared.open(kind.install) } label: { ButtonText(text: L("Zainstaluj"), icon: "external-link") }.buttonStyle(.pirx)
                    } else {
                        if isChosen { Button(model.checks[kind] == .running ? L("Pytam") : L("Sprawdź")) { model.check(kind) }.buttonStyle(.pirx).disabled(model.checks[kind] == .running) }
                        if kind == brain, isChosen { Pill(text: L("Używany"), tone: .good) } else {
                            Button(L("Użyj")) { model.use(kind) }.buttonStyle(.pirx)
                        }
                        if kind == .here, kind != brain {
                            Button { HereStore.shared.delete(); model.refresh(); model.changed() } label: { Icon(name: "trash-2", size: 15) }.buttonStyle(.pirx).accessibilityLabel(L("Usuń \(kind.name) z dysku"))
                        }
                    }
                }
            }
        }
        if isChosen { if brain == .own { OwnModelCard(model: model) } else if brain == .here { hereCard } else { subscription(brain) } }
        if brain != .own, model.showsOwnModel { OwnModelCard(model: model) }
        if !isEmbedded, brain != .here { longWork }
    }

    private var hereCard: some View {
        Card(L("Model Pirxa"), L("Gemma 4 E2B dostrojona do sterowania komputerem. Zrobił ją Kamil Pyć w projekcie Skyfall, za co wielkie dzięki")) {
            Row(name: L("Do czego się nadaje"), detail: L("Klikanie, wpisywanie, szukanie, przewijanie i pytania o to, co widać. Dłuższe zadania w kilku aplikacjach lepiej zostawić Claude albo Codexowi"), isFirst: true) { EmptyView() }
            Row(name: L("Czego nie robi"), detail: L("Pracy w tle, kont, zasad z Miejsc i pytań o fragment ekranu. Do tego wybierz Claude, Codexa albo własny model")) { EmptyView() }
            Row(name: L("Strona modelu"), detail: "huggingface.co/KamilPyc") { Button(L("Otwórz")) { NSWorkspace.shared.open(URL(string: "https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai")!) }.buttonStyle(.pirx) }
        }
    }

    private var longWork: some View {
        Card(L("Długie zadania"), L("Każdy krok to pytanie do modelu, więc zużywa limit albo pieniądze")) {
            Row(name: L("Zapytaj, czy iść dalej"), detail: L("Po tylu krokach Pirx czeka na Twoją zgodę"), isFirst: true) {
                Segments(options: [(20, "20"), (40, "40"), (100, "100"), (0, L("Nigdy"))], selection: model.binding({ model.prefs.stepLimit }, { model.prefs.stepLimit = $0 }))
            }
        }
    }

    private func detail(_ kind: BrainKind) -> String {
        if kind == .here, !HereModel.fits { return L("Bez konta i bez internetu. Wymaga macOS 27") }
        if kind == .here, model.checks[kind] ?? .idle == .idle { return L("Bez konta i bez internetu, proste zadania") }
        if kind == .own, model.checks[kind] ?? .idle == .idle { return L("Ollama albo LM Studio na tym Macu, OpenRouter i podobne") }
        return model.ready.contains(kind) ? status(kind) : L("Brak na tym Macu. Logowanie: „\(kind.login)” w Terminalu")
    }

    private func subscription(_ brain: BrainKind) -> some View {
        Card(title: "Model", detail: brain.models.first { $0.id == model.prefs.model(brain) }?.detail, trailing: {
            Segments(options: brain.models.map { ($0.id, $0.name) }, selection: model.binding({ model.prefs.model(brain) }, { model.prefs.setModel($0, brain) }))
        }) {
            Row(name: L("Szuka w internecie"), detail: L("Gdy odpowiedzi nie ma na ekranie")) {
                toggle(L("Szuka w internecie"), { model.prefs.searchesWeb }, { model.prefs.searchesWeb = $0 })
            }
            if brain == .codex {
                Row(name: L("Szybka kolejka"), detail: L("Krótszy czas odpowiedzi, większe zużycie limitu")) { toggle(L("Szybka kolejka"), { model.prefs.codexFast }, { model.prefs.codexFast = $0 }) }
            }
        }
    }

    private func toggle(_ name: String, _ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> some View {
        Toggle(name, isOn: model.binding(get, set)).toggleStyle(PirxSwitch())
    }

    private func status(_ kind: BrainKind) -> String {
        switch model.checks[kind] ?? .idle {
        case .idle: L("Zainstalowany")
        case .running: L("Czekam na odpowiedź")
        case .works(let how): how
        case .failed(let why): why
        }
    }
}

/// Adres, nazwa i klucz modelu spoza Claude i Codexa.
private struct HereDownload: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject private var store = HereStore.shared

    var body: some View {
        switch store.stage {
        case .downloading(let part):
            ProgressView(value: part).frame(width: 90)
            Text("\(Int(part * 100))%").font(Look.mono(12)).foregroundStyle(Look.muted)
            Button(L("Przerwij")) { store.cancel() }.buttonStyle(.pirx)
        case .checking: Text(L("Sprawdzam")).font(Look.sans(12)).foregroundStyle(Look.muted)
        case .failed(let why):
            Text(why).font(Look.sans(12)).foregroundStyle(Color(hex: 0xB42318)).frame(maxWidth: 220)
            get
        case .idle: if HereModel.fits { get }
        }
    }

    private var get: some View {
        Button {
            store.ready = { model.refresh(); model.use(.here) }
            store.download()
        } label: { ButtonText(text: L("3,2 GB"), icon: "download") }.buttonStyle(.pirx).accessibilityLabel(L("Pobierz model Pirxa, 3,2 GB"))
    }
}

private struct OwnModelCard: View {
    @ObservedObject var model: SettingsModel
    @State private var key = ""
    @State private var hasKey = !ModelKey.read().isEmpty
    @State private var problem = ""
    @State private var found: [String] = []
    @State private var isAsking = false
    @State private var news = ""

    private var place: ApiBrain.Place { model.prefs.ownPlace }
    private static let providers = [("http://localhost:11434/v1", "Ollama"), ("http://localhost:1234/v1", "LM Studio"), ("https://openrouter.ai/api/v1", "OpenRouter"), ("", L("Inny"))]

    /// Co ma do zaoferowania program albo dostawca. Pytanie nie zawiera niczego poza kluczem.
    private func list() async {
        guard let url = place.models else { return found = [] }
        isAsking = true
        defer { isAsking = false }
        var request = URLRequest(url: url, timeoutInterval: 8)
        let key = ModelKey.read()
        if !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let answer = try? await URLSession.shared.data(for: request)
        let models = answer.flatMap { try? JSONSerialization.jsonObject(with: $0.0) as? [String: Any] }?["data"] as? [[String: Any]]
        found = models?.compactMap { $0["id"] as? String }.sorted() ?? []
        let name = Self.providers.first { $0.0 == model.prefs.ownAddress }?.1 ?? L("Serwer")
        news = models == nil ? L("\(name) nie odpowiada. Uruchom program i odśwież listę") : found.isEmpty ? L("\(name) działa, ale nie ma jeszcze żadnego modelu") : L("\(found.count) \(polishCount(found.count, "model", L("modele"), L("modeli"))) do wyboru")
    }

    var body: some View {
        Card(title: L("Własny model"), detail: L("Musi umieć używać narzędzi"), trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: 16) {
                Segments(options: Self.providers, selection: model.binding({ Self.providers.contains { $0.0 == model.prefs.ownAddress } ? model.prefs.ownAddress : "" }, { model.prefs.ownAddress = $0 }))
                line(L("Adres"), place.url == nil ? L("Zacznij od https:// albo http://localhost") : where_, isBad: place.url == nil) {
                    Field(label: L("Adres"), prompt: "https://openrouter.ai/api/v1", text: model.binding({ model.prefs.ownAddress }, { model.prefs.ownAddress = $0 }))
                }
                line(L("Nazwa modelu"), news.isEmpty ? L("Tak, jak podaje ją program albo dostawca") : news, isBad: false) {
                    HStack(spacing: 8) {
                        Field(label: L("Nazwa modelu"), prompt: L("na przykład qwen3:14b"), text: model.binding({ model.prefs.model(.own) }, { model.prefs.setModel($0, .own) }))
                        if found.isEmpty {
                            Button(isAsking ? L("Szukam") : L("Pobierz listę")) { Task { await list() } }.buttonStyle(.pirx).disabled(isAsking || place.url == nil)
                        } else {
                            Menu(L("Wybierz")) { ForEach(found, id: \.self) { name in Button(name) { model.prefs.setModel(name, .own); model.changed() } } }.menuStyle(.button).buttonStyle(.pirx).fixedSize()
                        }
                    }
                }
                line(L("Klucz"), problem.isEmpty ? (hasKey ? L("Zapisany w pęku kluczy Pirxa") : L("Model na tym Macu go nie potrzebuje")) : problem, isBad: !problem.isEmpty) {
                    HStack(spacing: 8) {
                        if hasKey {
                            Text("••••••••••••").font(Look.mono(13)).foregroundStyle(Look.muted).accessibilityLabel(L("Klucz jest zapisany"))
                            Spacer()
                            Button(L("Usuń klucz")) { ModelKey.save(""); hasKey = false; model.changed() }.buttonStyle(.pirx)
                        } else {
                            Field(label: L("Klucz"), prompt: L("Wklej klucz"), text: $key, isSecret: true).onSubmit(save)
                            Button(L("Zapisz"), action: save).buttonStyle(.pirx).disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 16)
            // Program na tym Macu można zapytać od razu; dostawcę w sieci dopiero po kliknięciu.
            .task(id: model.prefs.ownAddress) {
                (found, news) = ([], "")
                if let host = place.url?.host, ApiBrain.Place.isLocal(host) { await list() }
            }
        }
    }

    private var where_: String {
        let host = place.url?.host ?? ""
        return ApiBrain.Place.isLocal(host) ? L("Treść okna nie opuszcza tego Maca") : L("Treść okna trafia do \(host)")
    }

    private func save() {
        hasKey = ModelKey.save(key) && !key.isEmpty
        problem = hasKey ? "" : L("Nie udało się zapisać klucza")
        if hasKey { key = "" }
        model.changed()
    }

    private func line(_ name: String, _ hint: String, isBad: Bool, @ViewBuilder field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(Look.sans(13, .medium)).foregroundStyle(Look.ink)
            field()
            Text(hint).font(Look.sans(12)).foregroundStyle(isBad ? Color(hex: 0xB42318) : Look.muted)
        }
    }
}

// MARK: Zgody

private struct ConsentPage: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        PageTitle(title: L("Zgody"), fact: L("Wysłanie, usunięcie i zakup potwierdzasz zawsze sam, kliknięciem"))
        Card(title: L("Nowa aplikacja"), detail: L("Pierwsze kliknięcie Pirxa w aplikacji, której jeszcze nie używał"), trailing: {
            Segments(
                options: [(ActingPolicy.ask, L("Pyta")), (.always, L("Działa bez pytania"))],
                selection: model.binding({ model.live.policy == .always ? .always : .ask }, { model.setPolicy($0) })
            )
        }) { EmptyView() }
        Card(L("Dostęp do Maca"), L("Włączasz go w Ustawieniach macOS")) {
            Row(name: L("Sterowanie (Dostępność)"), detail: L("Czyta okna, klika i pisze"), isFirst: true) {
                Pill(text: model.accessibility ? L("Włączone") : L("Brak"), tone: model.accessibility ? .good : .bad)
                Button(model.accessibility ? L("Pokaż") : L("Włącz")) {
                    if model.accessibility { model.permissions.openAccessibilitySettings() } else { Task { await model.permissions.requestAccessibility() } }
                }
                .buttonStyle(.pirx)
            }
            Row(name: L("Obraz okna (Nagrywanie ekranu)"), detail: model.screen ? L("Pytania o fragment ekranu, zrzuty, rysunki, mapy i gry") : L("Pytania o fragment ekranu, zrzuty, rysunki, mapy i gry. Po włączeniu uruchom Pirxa ponownie")) {
                Pill(text: model.screen ? L("Włączone") : L("Brak"), tone: model.screen ? .good : .plain)
                if !model.screen { Button(L("Uruchom ponownie")) { model.permissions.relaunch() }.buttonStyle(.pirx) }
                Button(model.screen ? L("Pokaż") : L("Włącz")) {
                    if model.screen { model.permissions.openScreenRecordingSettings() } else { DragHelp.shared.askForPictures() }
                }
                .buttonStyle(.pirx)
            }
        }
        let history = HistorySettings()
        Card(title: L("Historia poleceń"), detail: L("Polecenia i kroki, tylko na tym Macu. Pokazuje je Start › Ostatnio zrobione"), trailing: {
            Segments(
                options: [(-1, L("Nie zapisuj")), (30, L("30 dni")), (0, L("Zawsze"))],
                selection: model.binding({ history.saves ? history.days ?? 0 : -1 }, { history.saves = $0 >= 0; if $0 >= 0 { history.days = $0 } })
            )
        }) { EmptyView() }
        let tools = AllowedTools(), allowed = model.live.allowedApps.sorted { $0.value < $1.value }
        Card(L("Ze zgodą na stałe"), allowed.isEmpty && tools.names.isEmpty ? L("Nikt. Aplikacje dochodzą, gdy klikniesz „Zawsze”") : nil) {
            ForEach(Array(allowed.enumerated()), id: \.element.key) { index, app in
                Row(logo: .app(app.key), name: shownName(app.key) ?? app.value, isFirst: index == 0) { undo { model.live.removeAllowedApp(bundleId: app.key) } }
            }
            ForEach(tools.names, id: \.self) { name in
                let tool = ToolUse(name: name, input: "")
                Row(name: tool.addOn, detail: tool.action) { undo { tools.remove(name) } }
            }
        }
        let guests = LiveSettings.guests, forGuests = guests.allowedApps.sorted { $0.value < $1.value }
        if !forGuests.isEmpty {
            Card(L("Ze zgodą na stałe dla sesji z terminala"), L("Claude Code i Codex mają zgody osobne od Twoich")) {
                ForEach(Array(forGuests.enumerated()), id: \.element.key) { index, app in
                    Row(logo: .app(app.key), name: shownName(app.key) ?? app.value, isFirst: index == 0) { undo { guests.removeAllowedApp(bundleId: app.key) } }
                }
            }
        }
        let blocked = model.live.blockedApps.sorted { $0.value < $1.value }
        Card(title: L("Zablokowane"), detail: L("Terminal i programy z hasłami są tu na stałe"), trailing: {
            Button {
                guard let (id, name) = chooseApp(L("Wybierz aplikację, w której Pirx ma nic nie robić.")) else { return }
                model.live.blockApp(bundleId: id, name: name)
                model.changed()
            } label: { ButtonText(text: L("Dodaj"), icon: "plus") }.buttonStyle(.pirx)
        }) {
            ForEach(Array(blocked.enumerated()), id: \.element.key) { index, app in
                Row(logo: .app(app.key), name: shownName(app.key) ?? app.value, isFirst: index == 0) { undo { model.live.unblockApp(bundleId: app.key) } }
            }
        }
    }

    private func undo(_ act: @escaping () -> Void) -> some View {
        Button(L("Cofnij")) {
            act()
            model.changed()
        }
        .buttonStyle(.pirx)
    }
}

// MARK: Dodatki

private struct AddOnsPage: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let known = model.prefs.knownConnectors, on = model.prefs.chosenConnectors.count
        PageTitle(title: L("Dodatki"), fact: model.prefs.brain != .claude ? L("Connectory i serwery działają tylko z Claude") : L("Odczyt można dozwolić na stałe, o każdą zmianę Pirx pyta"))
        AgentsCard(model: model)
        Card(title: L("Connectory z konta Claude"), detail: !model.connectorsProblem.isEmpty ? model.connectorsProblem : known.isEmpty ? L("Usługi podłączone na claude.ai, na przykład Gmail albo Notion. Pirx może z nich korzystać") : L("\(on) z \(known.count) włączonych"), trailing: {
            Button { model.listConnectors() } label: { ButtonText(text: model.isListing ? L("Sprawdzam") : known.isEmpty ? L("Pobierz listę") : L("Odśwież"), icon: "refresh-cw") }
                .buttonStyle(.pirx).disabled(model.isListing)
        }) {
            ForEach(Array(known.enumerated()), id: \.element) { index, name in
                Row(name: name, isFirst: index == 0) {
                    Toggle(name, isOn: model.binding({ model.prefs.chosenConnectors.contains(name) }, { on in
                        model.prefs.chosenConnectors = model.prefs.chosenConnectors.filter { $0 != name } + (on ? [name] : [])
                    })).toggleStyle(PirxSwitch())
                }
            }
        }
        Card(title: L("Własne serwery MCP"), detail: L("Serwer MCP to program, który daje modelowi dostęp do usługi. Adres zaczyna się od https://, polecenie uruchamia program na tym Macu"), trailing: {
            Button { model.prefs.servers.append(AddOns.Server(name: "", target: "", isOn: false)); model.changed() } label: { ButtonText(text: L("Dodaj"), icon: "plus") }
                .buttonStyle(.pirx)
        }) {
            ForEach(model.prefs.servers) { server in
                HStack(spacing: 8) {
                    Field(label: L("Nazwa"), prompt: L("Nazwa"), text: field(server, \.name)).frame(width: 140)
                    Field(label: L("Adres albo polecenie"), prompt: L("https://… albo npx pakiet"), text: field(server, \.target))
                    Toggle("\(L("Włączony")): \(server.name)", isOn: model.binding({ current(server)?.isOn ?? false }, { on in change(server) { $0.isOn = on } }))
                        .toggleStyle(PirxSwitch())
                    Button { model.prefs.servers.removeAll { $0.id == server.id }; model.changed() } label: { Icon(name: "trash-2", size: 15) }
                        .buttonStyle(.pirx).accessibilityLabel(L("Usuń \(server.name)"))
                }
                .padding(.horizontal, 20).padding(.bottom, 8)
            }
        }
    }

    private func current(_ server: AddOns.Server) -> AddOns.Server? { model.prefs.servers.first { $0.id == server.id } }

    private func change(_ server: AddOns.Server, _ edit: (inout AddOns.Server) -> Void) {
        var all = model.prefs.servers
        guard let index = all.firstIndex(where: { $0.id == server.id }) else { return }
        edit(&all[index])
        model.prefs.servers = all
    }

    private func field(_ server: AddOns.Server, _ path: WritableKeyPath<AddOns.Server, String>) -> Binding<String> {
        model.binding({ current(server)?[keyPath: path] ?? "" }) { value in change(server) { $0[keyPath: path] = value } }
    }
}

// MARK: Polecenia

private struct RequestsPage: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let count = model.prefs.saved.count
        PageTitle(title: L("Polecenia"), fact: L("\(count) \(polishCount(count, L("zapisane"), L("zapisane"), L("zapisanych"))). Wpisz albo powiedz samą nazwę, a z porą lub folderem ruszą same"))
        Card(title: L("Zapisane"), trailing: {
            Button { model.teach() } label: { ButtonText(text: L("Pokaż Pirxowi"), icon: "mouse-pointer-click") }.buttonStyle(.pirx)
            Button { model.prefs.saved.append(SavedRequest()); model.changed() } label: { ButtonText(text: L("Dodaj"), icon: "plus") }.buttonStyle(.pirx)
        }) {
            if model.prefs.saved.isEmpty {
                Text(L("Pusto. Pokaż Pirxowi, jak coś robisz, dodaj polecenie albo po udanym zadaniu powiedz „zapisz to jako Raport”."))
                    .font(Look.sans(13)).foregroundStyle(Look.muted).padding(.horizontal, 20).padding(.bottom, 16)
            }
            ForEach(model.prefs.saved) { item in
                if item.id != model.prefs.saved.first?.id { Look.divider.frame(height: 1).padding(.horizontal, 20).padding(.bottom, 16) }
                HStack(alignment: .top, spacing: 8) {
                    Field(label: L("Nazwa"), prompt: L("Nazwa"), text: field(item, \.name)).frame(width: 140)
                    Field(label: L("Polecenie"), prompt: L("Całe polecenie"), text: field(item, \.text), lines: 1...4)
                    Button { model.prefs.saved.removeAll { $0.id == item.id }; model.changed() } label: { Icon(name: "trash-2", size: 15) }
                        .buttonStyle(.pirx).accessibilityLabel(L("Usuń \(item.name)"))
                }
                .padding(.horizontal, 20).padding(.bottom, 8)
                let gaps = Gaps.names(in: item.text), isKnown = Recipes.shared.recipe(for: item.text) != nil
                VStack(alignment: .leading, spacing: 8) {
                    if !gaps.isEmpty, item.folder == nil {
                        Text(gaps.count == 1 ? L("Z luką rusza na życzenie („\(item.name)” i to, co ma w niej być) albo dla każdego nowego pliku") : L("Z luką rusza tylko na życzenie: \(item.name) i to, co ma w niej być")).font(Look.sans(12)).foregroundStyle(Look.muted)
                    }
                    HStack(spacing: 8) {
                        if gaps.isEmpty, item.folder == nil { TimeLine(when: value(item, \.when)).fixedSize(horizontal: item.when == nil, vertical: false) }
                        if gaps.count < 2, item.when == nil { FolderLine(folder: value(item, \.folder)) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, isKnown ? 8 : 14)
                if let recipe = Recipes.shared.recipe(for: item.text) {
                    HStack(spacing: 8) {
                        Pill(text: L("Od ręki, \(recipe.count) \(polishCount(recipe.count, L("krok"), L("kroki"), L("kroków")))"), tone: .good)
                        Text(L("Pirx zna drogę i nie pyta modelu")).font(Look.sans(12)).foregroundStyle(Look.muted)
                        Spacer()
                        Button(L("Zapomnij drogę")) { Recipes.shared.forget(item.text); model.changed() }.buttonStyle(.pirxQuiet)
                    }
                    .padding(.horizontal, 20).padding(.bottom, 16)
                }
            }
        }
    }

    private func value<T>(_ item: SavedRequest, _ path: WritableKeyPath<SavedRequest, T?>) -> Binding<T?> {
        Binding(get: { model.prefs.saved.first { $0.id == item.id }?[keyPath: path] }, set: { new in
            var all = model.prefs.saved
            guard let index = all.firstIndex(where: { $0.id == item.id }) else { return }
            all[index][keyPath: path] = new
            model.prefs.saved = all
            model.changed()
        })
    }

    private func field(_ item: SavedRequest, _ path: WritableKeyPath<SavedRequest, String>) -> Binding<String> {
        model.binding({ model.prefs.saved.first { $0.id == item.id }?[keyPath: path] ?? "" }) { value in
            var all = model.prefs.saved
            guard let index = all.firstIndex(where: { $0.id == item.id }) else { return }
            all[index][keyPath: path] = value
            model.prefs.saved = all
        }
    }
}

/// Folder, w którym nowy plik uruchamia polecenie.
private struct FolderLine: View {
    @Binding var folder: FolderWatch?

    private func choose() {
        let panel = NSOpenPanel()
        (panel.canChooseDirectories, panel.canChooseFiles, panel.prompt) = (true, false, L("Wybierz"))
        panel.directoryURL = folder?.folder ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        folder = FolderWatch(path: url.path, kind: folder?.kind ?? .any)
    }

    var body: some View {
        if let now = folder {
            Text(L("Przy każdym nowym pliku")).font(Look.sans(13)).foregroundStyle(Look.muted).fixedSize()
            Menu(now.kind.words) {
                ForEach(FolderWatch.Kind.allCases, id: \.self) { kind in Button(kind.words) { folder?.kind = kind } }
            }.menuStyle(.button).buttonStyle(.pirx).fixedSize().accessibilityLabel(L("Rodzaj pliku"))
            Button { choose() } label: { ButtonText(text: FileManager.default.displayName(atPath: now.folder.path), icon: "folder") }.buttonStyle(.pirx).accessibilityLabel(L("Folder"))
            if (try? now.next()) == nil, (try? FileManager.default.contentsOfDirectory(atPath: now.folder.path)) == nil { Text(L("Pirx go nie widzi")).font(Look.sans(12)).foregroundStyle(Color(hex: 0xB42318)) }
            Spacer()
            Button(L("Usuń folder")) { folder = nil }.buttonStyle(.pirxQuiet)
        } else {
            Button(L("Nowy plik w folderze")) { choose() }.buttonStyle(.pirxQuiet).padding(.leading, -10)
            Spacer()
        }
    }
}

/// O jakiej porze polecenie rusza samo.
private struct TimeLine: View {
    @Binding var when: Schedule?
    /// To, co człowiek właśnie pisze; zła godzina nie psuje zapisanej.
    @State private var typed = ""

    private func setMinute(_ text: String) {
        guard var new = when, let minute = Schedule.minute(text), minute != new.minute else { return }
        (new.minute, new.after) = (minute, Date())
        when = new
    }

    private func setWeekday(_ day: Int) {
        guard var new = when else { return }
        (new.weekdays, new.after) = ([day], Date())
        when = new
    }

    private func setDays(_ days: Schedule.Days) {
        guard var new = when, days != new.days else { return }
        (new.days, new.after) = (days, Date())
        if days == .weekly, new.weekdays == nil { new.weekdays = [Calendar.current.component(.weekday, from: Date())] }
        when = new
    }

    private func kinds(_ now: Schedule) -> some View {
        Segments(options: [(Schedule.Days.daily, L("Codziennie")), (.workdays, L("W dni robocze")), (.weekly, L("Co tydzień")), (.hourly, L("Co godzinę"))], selection: Binding(get: { now.days }, set: { setDays($0) }))
    }

    @ViewBuilder private func details(_ now: Schedule) -> some View {
        if now.days == .weekly {
            Menu(now.weekdays?.count == 1 ? Schedule.everyDay(now.weekdays![0]).split(separator: " ").last.map(String.init) ?? "" : L("kilka dni")) {
                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in Button(Schedule.everyDay(day)) { setWeekday(day) } }
            }.menuStyle(.button).buttonStyle(.pirx).fixedSize()
        }
        if now.days == .hourly {
            if now.every ?? 60 != 60 { Text(now.words()).font(Look.sans(13)).foregroundStyle(Look.muted) }
        } else {
            if now.days != .weekly { Text(L("o godzinie")).font(Look.sans(13)).foregroundStyle(Look.muted).fixedSize() }
            Field(label: L("Godzina"), prompt: "8:00", text: $typed).frame(width: 74)
                .onChange(of: typed) { _, new in setMinute(new) }
        }
        if now.days != .hourly, Schedule.minute(typed) == nil { Text(L("Wpisz jak 8:30")).font(Look.sans(12)).foregroundStyle(Color(hex: 0xB42318)) }
    }

    var body: some View {
        HStack(spacing: 8) {
            if let now = when {
                if now.days == .once {
                    Pill(text: now.words(), tone: .accent)
                } else {
                    // W wąskim oknie dzień i godzina schodzą do drugiego wiersza.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { kinds(now); details(now) }
                        VStack(alignment: .leading, spacing: 8) { kinds(now); HStack(spacing: 8) { details(now) } }
                    }
                }
                Spacer()
                Button(L("Usuń porę")) { when = nil }.buttonStyle(.pirxQuiet)
            } else {
                Button(L("Ustaw porę")) { when = Schedule(days: .daily, minute: 8 * 60, after: Date()) }.buttonStyle(.pirxQuiet).padding(.leading, -10)
                Spacer()
            }
        }
        .onAppear { typed = when?.clock ?? "" }
        .onChange(of: when?.days) { typed = when?.clock ?? "" }
    }
}

// MARK: O Tobie

/// Co Pirx wie o aplikacjach i stronach: mapy z kalibracji i wskazówki z zadań.
/// Nazwa, jaką aplikacja ma w Finderze: „Kalendarz”, nie „Calendar”.
func shownName(_ bundleId: String) -> String? {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") }
}

private struct AboutPage: View {
    @ObservedObject var model: SettingsModel
    @State private var text = ""
    /// Co było w ustawieniach, gdy pole się wypełniło.
    @State private var loaded = ""

    var body: some View {
        PageTitle(title: L("O Tobie"), fact: L("Dołączane do każdego polecenia"))
        Card(L("Notatka"), L("Możesz też powiedzieć: „zapamiętaj, że wolę krótkie odpowiedzi”")) {
            Field(label: L("O mnie"), prompt: L("Maile podpisuję samym imieniem. Notatki trzymam w Obsidianie."), text: $text, lines: 8...18)
                .padding(.horizontal, 20).padding(.bottom, 16)
        }
        .onAppear { (text, loaded) = (model.prefs.about, model.prefs.about) }
        // Zmiana zaczyna nową rozmowę, więc nie zapisujemy po każdej literze.
        .task(id: text) {
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { save() }
        }
        .onDisappear { save() }
    }

    private func save() {
        // Fakt zapamiętany głosem przy otwartym oknie nie może zniknąć pod starą treścią pola.
        guard text != loaded else { return }
        let now = model.prefs.about
        if now != loaded, now.hasPrefix(loaded) { text += now.dropFirst(loaded.count) }
        (model.prefs.about, loaded) = (text, text)
    }
}

/// Jedno okno konfiguracji: otwarte zostaje, dopóki się go nie zamknie.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    let model: SettingsModel
    private var window: NSWindow?

    init(model: SettingsModel) { self.model = model }

    /// Zamknięte znika całe, żeby w tle niczego nie odświeżało.
    func windowWillClose(_ notification: Notification) { window = nil }

    func show(_ tab: SettingsTab? = nil) {
        if let tab { model.tab = tab }
        model.refresh()
        let window = window ?? {
            let new = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            new.title = "Pirx"
            // Własny wygląd od krawędzi do krawędzi; zostają tylko trzy przyciski okna.
            new.titleVisibility = .hidden
            new.titlebarAppearsTransparent = true
            new.isMovableByWindowBackground = true
            new.backgroundColor = NSColor(Look.back)
            // Wzór jest jasny; pasek poleceń dalej idzie za systemem.
            new.appearance = NSAppearance(named: .aqua)
            new.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            new.setContentSize(NSSize(width: 1000, height: 700))
            new.isReleasedWhenClosed = false
            new.delegate = self
            new.center()
            return new
        }()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // Pierwsze pole nie zabiera kursora od razu.
        window.makeFirstResponder(nil)
    }
}
