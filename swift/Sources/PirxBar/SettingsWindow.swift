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
        case .voice: "Głos"
        case .brain: "Mózg"
        case .consent: "Zgody"
        case .accounts: "Konta"
        case .places: "Miejsca"
        case .addOns: "Dodatki"
        case .requests: "Polecenia"
        case .about: "O Tobie"
        case .info: "O Pirxie"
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
    var tryIt: (String) -> Void = { _ in }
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
                trial = text.map { $0.isEmpty ? .failed("Nic nie słyszę. Sprawdź mikrofon.") : .heard($0) } ?? .failed("Nie udało się przepisać.")
            }
        } else if trial != .writing {
            trial = .listening
            Task {
                Task { try? await SpeechEngine.shared.load(speech) }
                do { try await recorder.start() } catch { trial = .failed("Pirx nie ma dostępu do mikrofonu. Włącz go w Ustawieniach systemowych.") }
            }
        }
    }

    @Published var isListing = false

    /// Zapytaj Claude Code, co jest podłączone na koncie. Trwa kilka sekund.
    func listConnectors() {
        guard !isListing, let claude = ClaudeBrain.findClaude() else { return }
        isListing = true
        Task {
            let found = await AddOns.connectors(claude: claude)
            if !found.isEmpty { prefs.knownConnectors = found }
            isListing = false
            changed()
        }
    }

    /// Zadaj mózgowi jedno pytanie i zmierz czas.
    func check(_ kind: BrainKind) {
        guard checks[kind] != .running else { return }
        checks[kind] = .running
        let socket = FileManager.default.temporaryDirectory.appendingPathComponent("sf-\(UUID().uuidString.prefix(6))")
        let brain = prefs.makeBrain(kind, socket: socket)
        checking = brain
        let began = Date()
        brain.ask("Odpowiedz jednym słowem: działa") { [weak self] event in
            Task { @MainActor in
                switch event {
                case .text, .using: return
                case .done: self?.checks[kind] = .works("Odpowiedział w \(String(format: "%.1f", Date().timeIntervalSince(began))) s")
                case .failed(let why): self?.checks[kind] = .failed(why)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: Look.appIcon).resizable().frame(width: 27, height: 27)
                Text("Pirx").font(Look.sans(17, .semibold)).foregroundStyle(Look.ink)
            }
            .padding(.horizontal, 8).padding(.bottom, 16)
            ForEach([SettingsTab.start, .voice, .brain, .consent, .accounts]) { item($0) }
            Text("Rozszerzenia").font(Look.sans(12, .medium)).foregroundStyle(Look.muted).padding(.horizontal, 8).padding(.top, 20).padding(.bottom, 4)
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
                let new = tab == .places ? AppHints.shared.all.filter { !$0.isKept }.count : 0
                if new > 0 { Pill(text: "\(new)", tone: .accent, hasDot: false).accessibilityLabel("\(new) do przejrzenia") }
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
        if model.accessibility, model.screen {
            Button { model.tab = .consent } label: {
                HStack(spacing: 8) {
                    Circle().fill(Color(hex: 0x2E8B57)).frame(width: 8, height: 8)
                    Text("Gotowy do pracy").font(Look.sans(12, .medium)).foregroundStyle(Look.muted)
                }
                .padding(.horizontal, 12).frame(height: 32).contentShape(Rectangle())
            }
            .buttonStyle(.plain).help("Dostęp do Maca jest włączony")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text("Dostęp do Maca").font(Look.sans(12, .medium)).foregroundStyle(Look.muted).padding(.bottom, 4)
                row("mouse-pointer-click", Color(hex: 0x151838), "Sterowanie", model.accessibility)
                row("eye", Color(hex: 0x4572F2), "Obraz okna", model.screen)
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
                Text(isOn ? "tak" : "brak").font(Look.mono(12)).foregroundStyle(isOn ? Color(hex: 0x24603A) : Color(hex: 0xB42318))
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
    @State private var recent: [Recent] = []

    var body: some View {
        let brain = model.prefs.brain, voice = model.voice.connector, granted = model.live.allowedApps.count
        PageTitle(title: "Co mam zrobić?", fact: "W dowolnej aplikacji naciśnij \(model.prefs.key.name) i napisz, albo przytrzymaj i mów")
        problems(brain)
        if model.accessibility, model.ready.contains(brain) { ask }
        Card("Jak pracuje") {
            Row(logo: .svg("brain"), name: "Mózg", detail: brain == .own ? "Własny model: \(model.prefs.model(.own))" : "\(brain.name), \(brain.modelName(model.prefs.model(brain))), internet \(model.prefs.searchesWeb ? "włączony" : "wyłączony")", isFirst: true) {
                Button("Zmień") { model.tab = .brain }.buttonStyle(.pirxQuiet).accessibilityLabel("Zmień mózg")
            }
            Row(logo: .svg("mic"), name: "Głos", detail: voice.map { $0.name + ($0.model == nil ? ", osobny program" : ", na tym Macu") } ?? "Wyłączony, tylko pisanie") {
                Button("Zmień") { model.tab = .voice }.buttonStyle(.pirxQuiet).accessibilityLabel("Zmień głos")
            }
            Row(logo: .svg("shield-check"), name: "Zgody", detail: (model.live.policy == .always ? "Działa bez pytania" : "Pyta w nowych aplikacjach") + ", \(granted) \(polishCount(granted, "aplikacja", "aplikacje", "aplikacji")) ze zgodą") {
                Button("Zmień") { model.tab = .consent }.buttonStyle(.pirxQuiet).accessibilityLabel("Zmień zgody")
            }
        }
        if !recent.isEmpty { Card("Ostatnie polecenia", "Zapisane tylko na tym Macu") {
            do {
                HStack(spacing: 0) {
                    Text("Polecenie").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Aplikacja").frame(width: 130, alignment: .leading)
                    Text("Wynik").frame(width: 110, alignment: .leading)
                    Text("Kiedy").frame(width: 104, alignment: .trailing)
                }
                .font(Look.sans(12)).foregroundStyle(Look.muted).padding(.horizontal, 12).frame(height: 32)
                .background(Look.strip, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).padding(.horizontal, 8)
            }
            ForEach(Array(recent.enumerated()), id: \.element.id) { index, item in
                if index > 0 { RowLine().padding(.horizontal, 20) }
                HStack(spacing: 0) {
                    Button { model.tryIt(item.request) } label: {
                        Text(item.request).font(Look.sans(13, .medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help("Wstaw do pola: \(item.request)").padding(.trailing, 16)
                    Text(item.app).foregroundStyle(Look.muted).lineLimit(1).frame(width: 130, alignment: .leading)
                    Pill(text: item.outcome.name, tone: item.outcome.tone).frame(width: 110, alignment: .leading)
                    Text(item.when).font(Look.mono(12)).foregroundStyle(Look.muted).frame(width: 104, alignment: .trailing)
                }
                .padding(.horizontal, 20).frame(height: 44)
            }
        }
        }
        Card(title: "Skróty", trailing: {
            Segments(options: KeyChoice.allCases.map { ($0, $0.name) }, selection: model.binding({ model.prefs.key }, { model.prefs.key = $0 }))
        }) {
            key("krótko", "Otwiera pole do pisania", true)
            key("przytrzymany", "Słucha, dopóki trzymasz", false)
            Row(name: "Pyta o obrysowany fragment ekranu") { Keys(text: model.prefs.key.fragment.name) }
            key("w trakcie pracy", "Dopowiadasz albo zmieniasz polecenie", false)
            Row(name: "Zatrzymuje pracę i zamyka odpowiedź") { Keys(text: "Esc") }
            Row(name: "Pracuje dalej w tle", detail: "Gdy przejdziesz do innej aplikacji. Wtedy zatrzymujesz go, naciskając Esc dwa razy") {
                Toggle("Pracuje dalej w tle", isOn: model.binding({ model.prefs.worksBehind }, { model.prefs.worksBehind = $0 })).toggleStyle(PirxSwitch())
            }
            Row(name: "Uruchamia się przy logowaniu") {
                Toggle("Uruchamia się przy logowaniu", isOn: Binding { model.startsAtLogin } set: { model.setStartsAtLogin($0) }).toggleStyle(PirxSwitch())
            }
        }
        .task {
            model.askStartsAtLogin()
            recent = await Task.detached { Recent.load() }.value
        }
    }

    /// To samo pole, które otwiera skrót, i kilka poleceń na początek.
    private var ask: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { model.tryIt("") } label: {
                HStack {
                    Text("Napisz polecenie").font(Look.sans(15)).foregroundStyle(Look.muted)
                    Spacer()
                    Keys(text: model.prefs.key.name)
                }
                .padding(.horizontal, 16).frame(height: 48).background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Look.borderStrong)).shadow(color: Look.ink.opacity(0.06), radius: 4, y: 2).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                ForEach(["Streść to, co mam na ekranie", "Ułóż to okno po lewej", "Przypomnij mi za 10 minut o herbacie"], id: \.self) { text in
                    Button(text) { model.tryIt(text) }.buttonStyle(.pirx)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func key(_ how: String, _ what: String, _ isFirst: Bool) -> some View {
        Row(name: what, isFirst: isFirst) { HStack(spacing: 8) { Text(how).font(Look.sans(12)).foregroundStyle(Look.muted); Keys(text: model.prefs.key.name) } }
    }

    @ViewBuilder private func problems(_ brain: BrainKind) -> some View {
        if !model.accessibility || !model.ready.contains(brain) {
            Card("Do zrobienia") {
                if !model.accessibility {
                    Row(name: "Włącz Pirxa w Dostępności", detail: "Ustawienia macOS › Prywatność i ochrona › Dostępność", isFirst: true) {
                        Button("Otwórz") { Task { await model.permissions.requestAccessibility() } }.buttonStyle(.pirxMain)
                    }
                }
                if !model.ready.contains(brain) {
                    if brain == .own {
                        Row(name: "Dokończ własny model", detail: "Wpisz adres i nazwę modelu", isFirst: model.accessibility) {
                            Button("Uzupełnij") { model.tab = .brain }.buttonStyle(.pirxMain)
                        }
                    } else {
                        Row(name: "Zainstaluj \(brain.name)", detail: "Potem zaloguj się w Terminalu poleceniem „\(brain.login)”", isFirst: model.accessibility) {
                        Button("Instrukcja") { NSWorkspace.shared.open(brain.install) }.buttonStyle(.pirxMain)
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
    enum Outcome {
        case done, stopped, failed
        var name: String { switch self { case .done: "Zrobione"; case .stopped: "Zatrzymane"; case .failed: "Nie wyszło" } }
        var tone: Pill.Tone { switch self { case .done: .good; case .stopped: .plain; case .failed: .bad } }
    }
    var id = UUID()
    var request: String, app: String, outcome: Outcome, date: Date

    var when: String {
        let time = date.formatted(.dateTime.hour().minute())
        return Calendar.current.isDateInToday(date) ? "dziś \(time)" : Calendar.current.isDateInYesterday(date) ? "wczoraj \(time)"
            : date.formatted(.dateTime.day().month(.twoDigits)) + " " + time
    }

    static func load(_ entries: [ActionLogEntry] = ActionLog.shared.entries(), limit: Int = 6) -> [Recent] {
        var all: [Recent] = []
        for entry in entries.reversed() where !entry.request.isEmpty {
            // Najnowszy wpis mówi, jak się skończyło; starsze mogą dodać aplikację.
            if let last = all.last, last.request == entry.request, last.date.timeIntervalSince(entry.timestamp) < 600 { continue }
            guard all.count < limit else { break }
            let outcome: Outcome = entry.result.hasPrefix("done") ? .done : entry.result.hasPrefix("failed") ? .failed : .stopped
            all.append(Recent(request: entry.request, app: entry.app ?? "", outcome: outcome, date: entry.timestamp))
        }
        return all
    }
}

// MARK: Głos

struct VoicePage: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject var store: SpeechStore
    /// W pierwszym uruchomieniu tytuł ma krok, nie strona.
    var isEmbedded = false
    @State private var draft: VoiceConnector?

    var body: some View {
        let chosen = model.voice.connector
        if !isEmbedded { PageTitle(title: "Głos", fact: chosen == nil ? "Wyłączony, polecenia tylko wpisujesz" : "Przytrzymaj \(model.prefs.key.held) i mów") }
        if let speech = chosen?.model { trial(speech) }
        Card("Modele na tym Macu", "Działają bez internetu i bez konta") {
            ForEach(SpeechModel.allCases) { speech in modelRow(speech, chosen?.id == speech.id) }
        }
        Card(title: "Programy", detail: "Pirx otwiera pole, a tekst wpisuje program", trailing: {
            if draft == nil { Button { choose() } label: { ButtonText(text: "Dodaj", icon: "plus") }.buttonStyle(.pirx) }
        }) {
            if draft != nil { newProgram }
            ForEach(Array(VoiceConnector.available().filter { $0.model == nil }.enumerated()), id: \.element.id) { index, program in
                Row(logo: .app(program.bundleId), name: program.name, detail: program.start == nil ? program.hint ?? "Mówisz jego skrótem, gdy pole jest otwarte" : "Włącza się razem z polem", isFirst: index == 0) {
                    if VoiceConnector.own().contains(where: { $0.id == program.id }) {
                        Button("Usuń") {
                            try? VoiceConnector.remove(program.id)
                            model.changed()
                        }
                        .buttonStyle(.pirx)
                    }
                    use(chosen?.id == program.id) { pick(program) }
                }
            }
        }
        Card("Po podyktowaniu") {
            Row(name: "Zaczyna od razu", detail: "Wyłączone: najpierw czytasz tekst i wciskasz Enter", isFirst: true) {
                Toggle("Zaczyna od razu", isOn: model.binding({ model.voice.sendsAtOnce }, { model.voice.sendsAtOnce = $0 }))
                    .toggleStyle(PirxSwitch())
            }
            Row(name: "Czyta odpowiedzi na głos", detail: "Bez internetu. Lepsze głosy: Ustawienia macOS › Dostępność") {
                Toggle("Czyta odpowiedzi na głos", isOn: model.binding({ model.prefs.speaks }, { model.prefs.speaks = $0 })).toggleStyle(PirxSwitch())
            }
            if model.prefs.speaks {
                Row(name: "Słucha po swoim pytaniu", detail: "Sam włącza mikrofon i kończy, gdy zamilkniesz. Potrzebny model mowy na tym Macu") {
                    Toggle("Słucha po swoim pytaniu", isOn: model.binding({ model.prefs.listensAfterQuestion }, { model.prefs.listensAfterQuestion = $0 })).toggleStyle(PirxSwitch())
                }
            }
            Row(name: "Bez głosu", detail: "Polecenia tylko wpisujesz") { use(chosen == nil) { pick(nil) } }
        }
        .onAppear { store.ready = { pick(VoiceConnector(id: $0.id, name: $0.name, bundleId: "")) } }
    }

    private func pick(_ connector: VoiceConnector?) {
        model.voice.connector = connector
        model.trial = .idle
        model.changed()
    }

    @ViewBuilder private func use(_ isChosen: Bool, _ choose: @escaping () -> Void) -> some View {
        if isChosen { Pill(text: "Używany", tone: .good) } else { Button("Użyj", action: choose).buttonStyle(.pirx) }
    }

    private func modelRow(_ speech: SpeechModel, _ isChosen: Bool) -> some View {
        VStack(spacing: 0) {
            Row(logo: .svg(speech.logo), name: speech.name, detail: detail(speech), isFirst: speech == .parakeet) {
                if speech == .parakeet, !isChosen { Pill(text: "Polecany", tone: .accent, hasDot: false) }
                switch store.stages[speech] {
                case .downloading, .preparing: Button("Przerwij") { store.cancel(speech) }.buttonStyle(.pirx)
                default:
                    if speech.isReady {
                        if !isChosen {
                            Button { store.delete(speech) } label: { Icon(name: "trash-2", size: 15) }.buttonStyle(.pirx).accessibilityLabel("Usuń \(speech.name) z dysku")
                        }
                        use(isChosen) { pick(VoiceConnector(id: speech.id, name: speech.name, bundleId: "")) }
                    } else {
                        Button { store.download(speech) } label: { ButtonText(text: "\(speech.megabytes) MB", icon: "download") }.buttonStyle(.pirx)
                            .accessibilityLabel("Pobierz \(speech.name), \(speech.megabytes) MB")
                    }
                }
            }
            if case .downloading(let part) = store.stages[speech] {
                HStack(spacing: 16) {
                    Progress(part: part)
                    Text("\(Int(part * Double(speech.megabytes))) / \(speech.megabytes) MB").font(Look.mono(12)).foregroundStyle(Look.muted)
                }
                .padding(.leading, 65).padding(.trailing, 20).padding(.bottom, 16)
                .accessibilityElement(children: .ignore).accessibilityLabel("Pobieranie").accessibilityValue("\(Int(part * 100)) procent")
            }
        }
    }

    private func detail(_ speech: SpeechModel) -> String {
        switch store.stages[speech] {
        case .preparing: speech == .parakeet ? "Przygotowuję" : "Przygotowuję, za pierwszym razem kilka minut"
        case .failed(let why): why
        default: speech.note
        }
    }

    private func trial(_ speech: SpeechModel) -> some View {
        Card("Próba", nil) {
            HStack(spacing: 16) {
                Group {
                    switch model.trial {
                    case .idle: Text("Powiedz zdanie i zobacz, co usłyszał \(speech.name)")
                    case .listening: Text("Słucham")
                    case .writing: Text("Przepisuję")
                    case .heard(let text): Text("„\(text)”").foregroundStyle(Look.ink).textSelection(.enabled)
                    case .failed(let why): Text(why)
                    }
                }
                .foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                Button { model.tryVoice(speech) } label: {
                    ButtonText(text: model.trial == .listening ? "Gotowe" : "Mów", icon: model.trial == .listening ? "check" : "mic")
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
            Field(label: "Link, który zaczyna słuchać", prompt: "Link, który zaczyna słuchać (opcjonalnie)", text: link(edited, \.start))
            Field(label: "Link, który kończy", prompt: "Link, który kończy (opcjonalnie)", text: link(edited, \.stop))
            HStack {
                Button("Dodaj") {
                    if let draft { try? VoiceConnector.add(draft) }
                    draft = nil
                    model.changed()
                }
                .buttonStyle(.pirxMain)
                Button("Anuluj") { draft = nil }.buttonStyle(.pirx)
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 16)
    }

    private func link(_ connector: Binding<VoiceConnector>, _ path: WritableKeyPath<VoiceConnector, URL?>) -> Binding<String> {
        Binding { connector.wrappedValue[keyPath: path]?.absoluteString ?? "" } set: { connector.wrappedValue[keyPath: path] = $0.isEmpty ? nil : URL(string: $0) }
    }

    private func choose() {
        guard let (id, name) = chooseApp("Wybierz program do dyktowania, który wpisuje tekst w miejscu kursora.") else { return }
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
        if !isEmbedded { PageTitle(title: "Mózg", fact: "Dostaje polecenie i treść okna na wierzchu\(brain == .own ? "" : ", na Twoim koncie \(brain.name)")") }
        Card(isEmbedded ? "Modele" : "Kto myśli", "Claude i Codex używają Twojego logowania i limitu") {
            ForEach(BrainKind.allCases) { kind in
                Row(logo: .svg(kind.logo), name: kind.name, detail: detail(kind), isFirst: kind == .claude) {
                    if kind == .own && !model.ready.contains(kind) {
                        if kind == brain, isChosen { Pill(text: "Do uzupełnienia", tone: .bad) } else {
                            Button("Ustaw") { model.use(kind) }.buttonStyle(.pirx)
                        }
                    } else if !model.ready.contains(kind) {
                        Button { NSWorkspace.shared.open(kind.install) } label: { ButtonText(text: "Zainstaluj", icon: "external-link") }.buttonStyle(.pirx)
                    } else {
                        if isChosen { Button(model.checks[kind] == .running ? "Pytam" : "Sprawdź") { model.check(kind) }.buttonStyle(.pirx).disabled(model.checks[kind] == .running) }
                        if kind == brain, isChosen { Pill(text: "Używany", tone: .good) } else {
                            Button("Użyj") { model.use(kind) }.buttonStyle(.pirx)
                        }
                    }
                }
            }
        }
        if isChosen { if brain == .own { OwnModelCard(model: model) } else { subscription(brain) } }
    }

    private func detail(_ kind: BrainKind) -> String {
        if kind == .own, model.checks[kind] ?? .idle == .idle { return "Ollama albo LM Studio na tym Macu, OpenRouter i podobne" }
        return model.ready.contains(kind) ? status(kind) : "Brak na tym Macu. Logowanie: „\(kind.login)” w Terminalu"
    }

    private func subscription(_ brain: BrainKind) -> some View {
        Card(title: "Model", detail: brain.models.first { $0.id == model.prefs.model(brain) }?.detail, trailing: {
            Segments(options: brain.models.map { ($0.id, $0.name) }, selection: model.binding({ model.prefs.model(brain) }, { model.prefs.setModel($0, brain) }))
        }) {
            Row(name: "Szuka w internecie", detail: "Gdy odpowiedzi nie ma na ekranie") {
                toggle("Szuka w internecie", { model.prefs.searchesWeb }, { model.prefs.searchesWeb = $0 })
            }
            if brain == .codex {
                Row(name: "Szybka kolejka", detail: "Krótszy czas odpowiedzi, większe zużycie limitu") { toggle("Szybka kolejka", { model.prefs.codexFast }, { model.prefs.codexFast = $0 }) }
            }
        }
    }

    private func toggle(_ name: String, _ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> some View {
        Toggle(name, isOn: model.binding(get, set)).toggleStyle(PirxSwitch())
    }

    private func status(_ kind: BrainKind) -> String {
        switch model.checks[kind] ?? .idle {
        case .idle: "Zainstalowany"
        case .running: "Czekam na odpowiedź"
        case .works(let how): how
        case .failed(let why): why
        }
    }
}

/// Adres, nazwa i klucz modelu spoza Claude i Codexa.
private struct OwnModelCard: View {
    @ObservedObject var model: SettingsModel
    @State private var key = ""
    @State private var hasKey = !ModelKey.read().isEmpty
    @State private var problem = ""
    @State private var found: [String] = []
    @State private var isAsking = false
    @State private var news = ""

    private var place: ApiBrain.Place { model.prefs.ownPlace }
    private static let providers = [("http://localhost:11434/v1", "Ollama"), ("http://localhost:1234/v1", "LM Studio"), ("https://openrouter.ai/api/v1", "OpenRouter"), ("", "Inny")]

    /// Co ma do zaoferowania program albo dostawca. Pytanie nie zawiera niczego poza kluczem.
    private func list() async {
        guard let url = place.url else { return found = [] }
        isAsking = true
        defer { isAsking = false }
        var request = URLRequest(url: url.appendingPathComponent("models"), timeoutInterval: 8)
        let key = ModelKey.read()
        if !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let answer = try? await URLSession.shared.data(for: request)
        let models = answer.flatMap { try? JSONSerialization.jsonObject(with: $0.0) as? [String: Any] }?["data"] as? [[String: Any]]
        found = models?.compactMap { $0["id"] as? String }.sorted() ?? []
        let name = Self.providers.first { $0.0 == model.prefs.ownAddress }?.1 ?? "Serwer"
        news = models == nil ? "\(name) nie odpowiada. Uruchom program i odśwież listę" : found.isEmpty ? "\(name) działa, ale nie ma jeszcze żadnego modelu" : "\(found.count) \(polishCount(found.count, "model", "modele", "modeli")) do wyboru"
    }

    var body: some View {
        Card(title: "Własny model", detail: "Musi umieć używać narzędzi", trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: 16) {
                Segments(options: Self.providers, selection: model.binding({ Self.providers.contains { $0.0 == model.prefs.ownAddress } ? model.prefs.ownAddress : "" }, { model.prefs.ownAddress = $0 }))
                line("Adres", place.url == nil ? "Zacznij od https:// albo http://localhost" : where_, isBad: place.url == nil) {
                    Field(label: "Adres", prompt: "https://openrouter.ai/api/v1", text: model.binding({ model.prefs.ownAddress }, { model.prefs.ownAddress = $0 }))
                }
                line("Nazwa modelu", news.isEmpty ? "Tak, jak podaje ją program albo dostawca" : news, isBad: false) {
                    HStack(spacing: 8) {
                        Field(label: "Nazwa modelu", prompt: "na przykład qwen3:14b", text: model.binding({ model.prefs.model(.own) }, { model.prefs.setModel($0, .own) }))
                        if found.isEmpty {
                            Button(isAsking ? "Szukam" : "Pobierz listę") { Task { await list() } }.buttonStyle(.pirx).disabled(isAsking || place.url == nil)
                        } else {
                            Menu("Wybierz") { ForEach(found, id: \.self) { name in Button(name) { model.prefs.setModel(name, .own); model.changed() } } }.menuStyle(.button).buttonStyle(.pirx).fixedSize()
                        }
                    }
                }
                line("Klucz", problem.isEmpty ? (hasKey ? "Zapisany w pęku kluczy Pirxa" : "Model na tym Macu go nie potrzebuje") : problem, isBad: !problem.isEmpty) {
                    HStack(spacing: 8) {
                        if hasKey {
                            Text("••••••••••••").font(Look.mono(13)).foregroundStyle(Look.muted).accessibilityLabel("Klucz jest zapisany")
                            Spacer()
                            Button("Usuń klucz") { ModelKey.save(""); hasKey = false; model.changed() }.buttonStyle(.pirx)
                        } else {
                            Field(label: "Klucz", prompt: "Wklej klucz", text: $key, isSecret: true).onSubmit(save)
                            Button("Zapisz", action: save).buttonStyle(.pirx).disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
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
        return ApiBrain.Place.isLocal(host) ? "Treść okna nie opuszcza tego Maca" : "Treść okna trafia do \(host)"
    }

    private func save() {
        hasKey = ModelKey.save(key) && !key.isEmpty
        problem = hasKey ? "" : "Nie udało się zapisać klucza"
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
        PageTitle(title: "Zgody", fact: "Wysłanie, usunięcie i zakup potwierdzasz zawsze sam, kliknięciem")
        Card(title: "Nowa aplikacja", detail: "Pierwsze kliknięcie Pirxa w aplikacji, której jeszcze nie używał", trailing: {
            Segments(
                options: [(ActingPolicy.ask, "Pyta"), (.always, "Działa bez pytania")],
                selection: model.binding({ model.live.policy == .always ? .always : .ask }, { model.setPolicy($0) })
            )
        }) { EmptyView() }
        Card("Dostęp do Maca", "Włączasz go w Ustawieniach macOS") {
            Row(name: "Sterowanie (Dostępność)", detail: "Czyta okna, klika i pisze", isFirst: true) {
                Pill(text: model.accessibility ? "Włączone" : "Brak", tone: model.accessibility ? .good : .bad)
                Button(model.accessibility ? "Pokaż" : "Włącz") {
                    if model.accessibility { model.permissions.openAccessibilitySettings() } else { Task { await model.permissions.requestAccessibility() } }
                }
                .buttonStyle(.pirx)
            }
            Row(name: "Obraz okna (Nagrywanie ekranu)", detail: model.screen ? "Rysunki, mapy i gry" : "Rysunki, mapy i gry. Po włączeniu uruchom Pirxa ponownie") {
                Pill(text: model.screen ? "Włączone" : "Brak", tone: model.screen ? .good : .plain)
                if !model.screen { Button("Uruchom ponownie") { model.permissions.relaunch() }.buttonStyle(.pirx) }
                Button(model.screen ? "Pokaż" : "Włącz") {
                    if !model.screen { model.permissions.requestScreenRecording() }
                    model.permissions.openScreenRecordingSettings()
                }
                .buttonStyle(.pirx)
            }
        }
        let tools = AllowedTools(), allowed = model.live.allowedApps.sorted { $0.value < $1.value }
        Card("Ze zgodą na stałe", allowed.isEmpty && tools.names.isEmpty ? "Nikt. Aplikacje dochodzą, gdy klikniesz „Zawsze”" : nil) {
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
            Card("Ze zgodą na stałe dla sesji z terminala", "Claude Code i Codex mają zgody osobne od Twoich") {
                ForEach(Array(forGuests.enumerated()), id: \.element.key) { index, app in
                    Row(logo: .app(app.key), name: shownName(app.key) ?? app.value, isFirst: index == 0) { undo { guests.removeAllowedApp(bundleId: app.key) } }
                }
            }
        }
        let blocked = model.live.blockedApps.sorted { $0.value < $1.value }
        Card(title: "Zablokowane", detail: "Terminal i programy z hasłami są tu na stałe", trailing: {
            Button {
                guard let (id, name) = chooseApp("Wybierz aplikację, w której Pirx ma nic nie robić.") else { return }
                model.live.blockApp(bundleId: id, name: name)
                model.changed()
            } label: { ButtonText(text: "Dodaj", icon: "plus") }.buttonStyle(.pirx)
        }) {
            ForEach(Array(blocked.enumerated()), id: \.element.key) { index, app in
                Row(logo: .app(app.key), name: shownName(app.key) ?? app.value, isFirst: index == 0) { undo { model.live.unblockApp(bundleId: app.key) } }
            }
        }
    }

    private func undo(_ act: @escaping () -> Void) -> some View {
        Button("Cofnij") {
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
        PageTitle(title: "Dodatki", fact: model.prefs.brain != .claude ? "Connectory i serwery działają tylko z Claude" : "Odczyt można dozwolić na stałe, o każdą zmianę Pirx pyta")
        Card(title: "Connectory z konta Claude", detail: known.isEmpty ? "Lista jeszcze niepobrana" : "\(on) z \(known.count) włączonych", trailing: {
            Button { model.listConnectors() } label: { ButtonText(text: model.isListing ? "Sprawdzam" : known.isEmpty ? "Pobierz listę" : "Odśwież", icon: "refresh-cw") }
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
        Card(title: "Własne serwery MCP", detail: "Polecenie uruchamia program na tym Macu", trailing: {
            Button { model.prefs.servers.append(AddOns.Server(name: "", target: "", isOn: false)); model.changed() } label: { ButtonText(text: "Dodaj", icon: "plus") }
                .buttonStyle(.pirx)
        }) {
            ForEach(model.prefs.servers) { server in
                HStack(spacing: 8) {
                    Field(label: "Nazwa", prompt: "Nazwa", text: field(server, \.name)).frame(width: 140)
                    Field(label: "Adres albo polecenie", prompt: "https://… albo npx pakiet", text: field(server, \.target))
                    Toggle("Włączony", isOn: model.binding({ current(server)?.isOn ?? false }, { on in change(server) { $0.isOn = on } }))
                        .toggleStyle(PirxSwitch())
                    Button { model.prefs.servers.removeAll { $0.id == server.id }; model.changed() } label: { Icon(name: "trash-2", size: 15) }
                        .buttonStyle(.pirx).accessibilityLabel("Usuń \(server.name)")
                }
                .padding(.horizontal, 20).padding(.bottom, 8)
            }
        }
        AgentsCard(model: model)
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

/// Claude Code i Codex, które mogą używać Pirxa jak narzędzia.
private struct AgentsCard: View {
    @ObservedObject var model: SettingsModel
    @State private var states: [AgentClient: AgentConnection] = [:]
    @State private var busy: AgentClient?
    @State private var failed: AgentClient?

    private var executable: String { Bundle.main.executablePath ?? "" }

    var body: some View {
        Card(title: "Claude Code i Codex", detail: rules, trailing: {
            Segments(options: [(Prefs.Agents.off, "Wyłączone"), (.look, "Czytają"), (.act, "Pytają"), (.alone, "Działają same")], selection: model.binding({ model.prefs.agents }, { model.prefs.agents = $0 }))
        }) {
            if model.prefs.agents != .off {
                VStack(spacing: 0) {
                    ForEach(AgentClient.allCases) { client in
                        Row(name: client.name, detail: detail(client), isFirst: client == AgentClient.allCases.first) { action(client) }
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .task { await refresh() }
    }

    private var rules: String {
        switch model.prefs.agents {
        case .off: "Sesja w terminalu może czytać okna i klikać przez Pirxa"
        case .look: "Czytają okna, niczego nie zmieniają"
        case .act: "Pytają o każdą aplikację i o ważne kroki"
        case .alone: "Robią, o co prosisz w terminalu, bez pytań. Potwierdzasz tylko płatność i zamknięcie konta"
        }
    }

    private func detail(_ client: AgentClient) -> String {
        if failed == client { return "Nie udało się. Spróbuj jeszcze raz" }
        return switch states[client] {
        case .added?: "Podłączony. Działa w każdej nowej sesji, wystarczy poprosić o coś na Macu"
        case .found?: "Podłącz raz i zacznij nową sesję"
        case .missing?: "Nie ma go na tym Macu"
        case nil: "Sprawdzam"
        }
    }

    @ViewBuilder private func action(_ client: AgentClient) -> some View {
        if busy == client { ProgressView().controlSize(.small) } else if let state = states[client], state != .missing {
            Button(state == .added ? "Odłącz" : "Podłącz") { change(client, connect: state != .added) }
                .buttonStyle(.pirx).disabled(busy != nil).accessibilityLabel("\(state == .added ? "Odłącz" : "Podłącz") \(client.name)")
        }
    }

    private func change(_ client: AgentClient, connect: Bool) {
        (busy, failed) = (client, nil)
        Task {
            let path = executable
            let isDone = await Task.detached { () -> Bool in
                (try? connect ? AgentInstaller().connect(client, executable: path) : AgentInstaller().remove(client)) != nil
            }.value
            await refresh()
            (busy, failed) = (nil, isDone ? nil : client)
        }
    }

    private func refresh() async {
        let path = executable
        states = await Task.detached { Dictionary(uniqueKeysWithValues: AgentClient.allCases.map { ($0, AgentInstaller().state(of: $0, executable: path)) }) }.value
    }
}

// MARK: Polecenia

private struct RequestsPage: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let count = model.prefs.saved.count
        PageTitle(title: "Polecenia", fact: "\(count) \(polishCount(count, "zapisane", "zapisane", "zapisanych")). Wpisz albo powiedz samą nazwę, a z porą ruszą same")
        Card(title: "Zapisane", trailing: {
            Button { model.prefs.saved.append(SavedRequest()); model.changed() } label: { ButtonText(text: "Dodaj", icon: "plus") }.buttonStyle(.pirx)
        }) {
            if model.prefs.saved.isEmpty {
                Text("Pusto. Dodaj tu polecenie albo po udanym zadaniu powiedz „zapisz to jako Raport”.")
                    .font(Look.sans(13)).foregroundStyle(Look.muted).padding(.horizontal, 20).padding(.bottom, 16)
            }
            ForEach(model.prefs.saved) { item in
                if item.id != model.prefs.saved.first?.id { Look.divider.frame(height: 1).padding(.horizontal, 20).padding(.bottom, 16) }
                HStack(alignment: .top, spacing: 8) {
                    Field(label: "Nazwa", prompt: "Nazwa", text: field(item, \.name)).frame(width: 140)
                    Field(label: "Polecenie", prompt: "Całe polecenie", text: field(item, \.text), lines: 1...4)
                    Button { model.prefs.saved.removeAll { $0.id == item.id }; model.changed() } label: { Icon(name: "trash-2", size: 15) }
                        .buttonStyle(.pirx).accessibilityLabel("Usuń \(item.name)")
                }
                .padding(.horizontal, 20).padding(.bottom, 8)
                TimeLine(when: Binding(get: { model.prefs.saved.first { $0.id == item.id }?.when }, set: { new in
                    var all = model.prefs.saved
                    guard let index = all.firstIndex(where: { $0.id == item.id }) else { return }
                    all[index].when = new
                    model.prefs.saved = all
                    model.changed()
                }))
                .padding(.horizontal, 20).padding(.bottom, Recipes.shared.recipe(for: item.text) == nil ? 14 : 8)
                if let recipe = Recipes.shared.recipe(for: item.text) {
                    HStack(spacing: 8) {
                        Pill(text: "Od ręki, \(recipe.count) \(polishCount(recipe.count, "krok", "kroki", "kroków"))", tone: .good)
                        Text("Pirx zna drogę i nie pyta modelu").font(Look.sans(12)).foregroundStyle(Look.muted)
                        Spacer()
                        Button("Zapomnij drogę") { Recipes.shared.forget(item.text); model.changed() }.buttonStyle(.pirxQuiet)
                    }
                    .padding(.horizontal, 20).padding(.bottom, 16)
                }
            }
        }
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

    var body: some View {
        HStack(spacing: 8) {
            if let now = when {
                if now.days == .once {
                    Pill(text: now.words(), tone: .accent)
                } else {
                    Segments(options: [(Schedule.Days.daily, "Codziennie"), (.workdays, "W dni robocze")], selection: Binding(get: { now.days }, set: { when?.days = $0 }))
                    Text("o").font(Look.sans(13)).foregroundStyle(Look.muted)
                    Field(label: "Godzina", prompt: "8:00", text: $typed).frame(width: 74)
                        .onChange(of: typed) { _, new in setMinute(new) }
                    if Schedule.minute(typed) == nil { Text("Wpisz jak 8:30").font(Look.sans(12)).foregroundStyle(Color(hex: 0xB42318)) }
                }
                Spacer()
                Button("Usuń porę") { when = nil }.buttonStyle(.pirxQuiet)
            } else {
                Button("Ustaw porę") { when = Schedule(days: .daily, minute: 8 * 60, after: Date()) }.buttonStyle(.pirxQuiet).padding(.leading, -10)
                Spacer()
            }
        }
        .onAppear { typed = when?.clock ?? "" }
        .onChange(of: when?.days) { typed = when?.clock ?? "" }
    }
}

// MARK: O Tobie

/// Co Pirx wie o aplikacjach i stronach: mapy z kalibracji i wskazówki z zadań.
private struct PlacesPage: View {
    @ObservedObject var model: SettingsModel
    @State private var open: String?

    var body: some View {
        let maps = AppMaps.shared.all.sorted { $0.made > $1.made }
        PageTitle(title: "Miejsca", fact: "Aplikacje i strony, które Pirx poznał")
        if maps.isEmpty, AppHints.shared.all.isEmpty {
            Card(title: "", trailing: { EmptyView() }) {
                EmptyState(icon: "map", title: "Pirx nie zna jeszcze żadnego miejsca", text: "Otwórz aplikację albo stronę, w której często pracujesz, i wywołaj Pirxa. Zaproponuje, że się w niej rozejrzy, i potem będzie działał szybciej.") { EmptyView() }
            }
        }
        Card(title: "Mapy", detail: model.prefs.offersMaps ? "W nowym miejscu Pirx proponuje kalibrację" : "Propozycje kalibracji są wyłączone", trailing: {
            Toggle("Proponuj kalibrację", isOn: model.binding({ model.prefs.offersMaps }, { model.prefs.offersMaps = $0 })).toggleStyle(PirxSwitch())
        }) {
            ForEach(Array(maps.enumerated()), id: \.element.id) { index, map in
                VStack(alignment: .leading, spacing: 0) {
                    Row(logo: .app(map.place.bundleId), name: map.place.name, detail: "Poznane \(map.made.formatted(.dateTime.day().month().year().locale(Locale(identifier: "pl_PL"))))", isFirst: index == 0) {
                        Button(open == map.id ? "Zwiń" : "Pokaż") { open = open == map.id ? nil : map.id }.buttonStyle(.pirx)
                        Button { AppMaps.shared.remove(map.id); model.changed() } label: { Icon(name: "trash-2", size: 15) }
                            .buttonStyle(.pirx).accessibilityLabel("Usuń mapę: \(map.place.name)")
                    }
                    if open == map.id {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(map.lines, id: \.self) { Text($0).font(Look.sans(12)).foregroundStyle(Look.nav).fixedSize(horizontal: false, vertical: true) }
                        }
                        .textSelection(.enabled).padding(.horizontal, 20).padding(.bottom, 16)
                    }
                }
            }
        }
        let hints = AppHints.shared.all
        Card(title: "Czego się nauczył", detail: "Wskazówki po trudniejszych zadaniach. Pirx używa tylko tych, które zachowasz", trailing: {
            Toggle("Uczy się", isOn: model.binding({ model.prefs.learns }, { model.prefs.learns = $0 })).toggleStyle(PirxSwitch())
        }) {
            ForEach(Array(hints.enumerated()), id: \.element.id) { index, hint in
                Row(logo: .app(hint.bundleId), name: hint.app, detail: hint.text, isFirst: index == 0) {
                    if hint.isKept { Pill(text: "Używana", tone: .good) } else {
                        Button("Zachowaj") { AppHints.shared.keep(hint.id); model.changed() }.buttonStyle(.pirx)
                    }
                    Button { AppHints.shared.remove(hint.id); model.changed() } label: { Icon(name: "trash-2", size: 15) }
                        .buttonStyle(.pirx).accessibilityLabel("Usuń wskazówkę")
                }
            }
        }
    }
}

/// Nazwa, jaką aplikacja ma w Finderze: „Kalendarz”, nie „Calendar”.
private func shownName(_ bundleId: String) -> String? {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") }
}

private struct AboutPage: View {
    @ObservedObject var model: SettingsModel
    @State private var text = ""
    /// Co było w ustawieniach, gdy pole się wypełniło.
    @State private var loaded = ""

    var body: some View {
        PageTitle(title: "O Tobie", fact: "Dołączane do każdego polecenia")
        Card("Notatka", "Możesz też powiedzieć: „zapamiętaj, że wolę krótkie odpowiedzi”") {
            Field(label: "O mnie", prompt: "Maile podpisuję samym imieniem. Notatki trzymam w Obsidianie.", text: $text, lines: 8...18)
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
