import AppKit
import Carbon.HIToolbox
import PirxCore
import PirxSession

/// Który program myśli.
enum BrainKind: String, CaseIterable, Identifiable {
    /// `own`: dowolny model pod adresem zgodnym z OpenAI, także na tym Macu.
    /// `here`: model Pirxa na tym Macu, bez konta i bez innego programu.
    case claude, codex, here, own

    var id: String { rawValue }
    var name: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .here: L("Model Pirxa")
        case .own: L("Własny model")
        }
    }
    /// Można go zapytać: program jest na Macu albo adres i nazwa modelu są wpisane.
    var isReady: Bool {
        switch self {
        case .claude: ClaudeBrain.findClaude() != nil
        case .codex: CodexBrain.findCodex() != nil
        case .here: HereModel.isInstalled
        case .own: Prefs().ownPlace.url != nil && !Prefs().model(.own).isEmpty
        }
    }
    var install: URL {
        switch self {
        case .claude: URL(string: "https://code.claude.com/docs/en/setup")!
        case .codex: URL(string: "https://developers.openai.com/codex/cli")!
        case .here, .own: URL(string: "https://ollama.com/download")!
        }
    }
    var login: String { self == .claude ? "claude" : "codex login" }
    /// Pierwszy jest domyślny. Opisy z pomiarów na MacBooku Air M1, 2026-12-23.
    var models: [(id: String, name: String, detail: String)] {
        self == .own || self == .here ? [] : self == .claude
            ? [("sonnet", "Sonnet", L("Na co dzień, szybki i dokładny")), ("opus", "Opus", L("Do trudniejszych zadań")), ("haiku", "Haiku", L("Najmniej zużywa limit, częściej się myli"))]
            : [("gpt-6.1-terra", "Terra", L("GPT-6.1, wyspecjalizowany w sterowaniu komputerem")), ("gpt-6.2-sol", "Sol", L("GPT-6.2, do trudniejszych zadań")), ("gpt-6-luna", "Luna", L("GPT-6, najmniej zużywa limit, częściej się myli"))]
    }
    func modelName(_ id: String) -> String { models.first { $0.id == id }?.name ?? id }
    var logo: String {
        switch self {
        case .claude: "logo-claude-color"
        case .codex: "logo-codex-color"
        case .here, .own: "brain"
        }
    }
}

/// Skrót, który otwiera pole.
enum KeyChoice: String, CaseIterable, Identifiable {
    case option, control, commandShift

    var id: String { rawValue }
    var name: String {
        switch self {
        case .option: L("⌥ Spacja")
        case .control: L("⌃ Spacja")
        case .commandShift: L("⇧⌘ Spacja")
        }
    }
    /// „Przytrzymaj ⌥ Spację”.
    var held: String { name.replacingOccurrences(of: L("Spacja"), with: L("Spację")) }
    /// To naciśnięcie jest naszym skrótem.
    func matches(_ flags: CGEventFlags) -> Bool {
        let wanted: CGEventFlags = switch self {
        case .option: .maskAlternate
        case .control: .maskControl
        case .commandShift: [.maskCommand, .maskShift]
        }
        return flags.intersection([.maskAlternate, .maskControl, .maskCommand, .maskShift]) == wanted
    }
    /// Ten sam skrót z jeszcze jednym klawiszem: pytanie o fragment ekranu.
    var fragment: (name: String, carbon: Int) {
        self == .commandShift ? (L("⌥⇧⌘ Spacja"), carbon | optionKey) : ("⇧" + name, carbon | shiftKey)
    }
    var carbon: Int {
        switch self {
        case .option: optionKey
        case .control: controlKey
        case .commandShift: cmdKey | shiftKey
        }
    }
}

/// Własne polecenie: krótka nazwa zamiast całego zdania.
struct SavedRequest: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = ""
    var text = ""
    /// nil: tylko na życzenie.
    var when: Schedule?
    /// Rusza przy każdym nowym pliku w tym folderze.
    var folder: FolderWatch?
}

/// Wszystkie ustawienia w jednym miejscu; okno konfiguracji tylko je pokazuje.
struct Prefs {
    static let changed = Notification.Name("pirx.prefsChanged")
    nonisolated(unsafe) var defaults: UserDefaults = Prefs.common
    /// Próba z osobnym folderem danych ma własne polecenia i wybory z tego okna. Zgody na aplikacje są osobno, w `LiveSettings`.
    nonisolated(unsafe) static let common = ProcessInfo.processInfo.environment["PIRX_DANE"] == nil ? UserDefaults.standard : UserDefaults(suiteName: "pl.simplify.pirx.proba") ?? .standard

    private func text(_ key: String) -> String? { defaults.string(forKey: "pirx.\(key)") }
    private func set(_ value: Any?, _ key: String) {
        defaults.set(value, forKey: "pirx.\(key)")
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }

    var brain: BrainKind {
        get { text("brain").flatMap(BrainKind.init) ?? (ClaudeBrain.findClaude() == nil && CodexBrain.findCodex() != nil ? .codex : .claude) }
        nonmutating set { set(newValue.rawValue, "brain") }
    }
    /// Człowiek sam wskazał, kto ma myśleć; wcześniej to tylko domysł z tego, co jest na Macu.
    var hasChosenBrain: Bool { text("brain") != nil }
    func model(_ kind: BrainKind) -> String {
        text("\(kind.rawValue)Model").flatMap { $0.isEmpty ? nil : $0 } ?? kind.models.first?.id ?? ""
    }
    func setModel(_ model: String, _ kind: BrainKind) { set(model, "\(kind.rawValue)Model") }
    /// Adres własnego modelu; na początek Ollama na tym Macu.
    var ownAddress: String {
        get { text("ownAddress") ?? "http://localhost:11434/v1" }
        nonmutating set { set(newValue, "ownAddress") }
    }
    /// Klucz leży w pęku kluczy, więc czytamy go dopiero przed pytaniem.
    var ownPlace: ApiBrain.Place { ApiBrain.Place(address: ownAddress) }
    /// Szybsza, droższa kolejka Codexa.
    var codexFast: Bool {
        get { defaults.bool(forKey: "pirx.codexFast") }
        nonmutating set { set(newValue, "codexFast") }
    }
    var searchesWeb: Bool {
        get { defaults.object(forKey: "pirx.web") as? Bool ?? true }
        nonmutating set { set(newValue, "web") }
    }
    /// Po tylu krokach modelu Pirx pyta, czy iść dalej; 0: nigdy.
    var stepLimit: Int {
        get { defaults.object(forKey: "pirx.stepLimit") == nil ? 40 : defaults.integer(forKey: "pirx.stepLimit") }
        nonmutating set { set(newValue, "stepLimit") }
    }
    /// Do kogo trafia treść okna; puste: zostaje na tym Macu.
    func owner(of kind: BrainKind) -> String {
        switch kind {
        case .claude: "Anthropic (Claude)"
        case .codex: "OpenAI (Codex)"
        case .here: ""
        case .own: ownPlace.url?.host.map { ApiBrain.Place.isLocal($0) ? L("program na tym Macu (\($0))") : $0 } ?? ""
        }
    }
    /// Kto mógłby dokończyć, gdy ten model doszedł do limitu.
    func other(than kind: BrainKind) -> BrainKind? { [.claude, .codex, .own].first { $0 != kind && $0.isReady } }
    var about: String {
        get { text("about") ?? "" }
        nonmutating set { set(newValue, "about") }
    }
    var key: KeyChoice {
        get { text("key").flatMap(KeyChoice.init) ?? .option }
        nonmutating set { set(newValue.rawValue, "key") }
    }
    var saved: [SavedRequest] {
        get { defaults.data(forKey: "pirx.saved").flatMap { try? JSONDecoder().decode([SavedRequest].self, from: $0) } ?? Self.examples }
        nonmutating set { set(try? JSONEncoder().encode(newValue), "saved") }
    }

    /// To jedno z zapisanych poleceń: jego droga może zostać zapamiętana.
    func form(of text: String) -> SavedForm? {
        let known = saved.filter { !$0.text.isEmpty && $0.when?.days != .once }
        if let same = known.first(where: { foldedWords($0.text) == foldedWords(text) }) { return SavedForm(template: same.text) }
        return known.lazy.compactMap { item in Gaps.values(of: text, in: item.text).map { SavedForm(template: item.text, values: $0) } }.first
    }

    /// Nazwa polecenia z lukami bez tego, co ma w nich być: „Faktura”. Czego brakuje; nil, gdy niczego.
    func missing(in text: String) -> (name: String, gaps: [String])? {
        for item in saved where !item.text.isEmpty {
            guard let values = Gaps.values(after: item.name, in: text, for: item.text) else { continue }
            let left = Gaps.names(in: item.text).filter { values[$0] == nil }
            return left.isEmpty ? nil : (item.name, left)
        }
        return nil
    }

    /// Czy pierwsze uruchomienie ma już za sobą. Przerwane wraca.
    static var isSetUp: Bool {
        get { UserDefaults.standard.bool(forKey: "pirx.setUp") }
        set { UserDefaults.standard.set(newValue, forKey: "pirx.setUp") }
    }

    /// Czy inni agenci na tym Macu mogą używać Pirxa i do czego.
    enum Agents: String { case off, look, act, alone }
    var agents: Agents {
        get { text("agents").flatMap(Agents.init) ?? .off }
        nonmutating set { set(newValue.rawValue, "agents") }
    }
    /// Dopóki nikt nie wybrał, pierwsza prośba kończy się pytaniem, a nie odmową.
    var hasChosenAgents: Bool { text("agents") != nil }
    var agentSettings: AgentSettings {
        var settings = AgentSettings()
        (settings.isOn, settings.access) = (agents != .off, agents == .look ? .look : .act)
        return settings
    }

    /// Czyta odpowiedzi na głos.
    var speaks: Bool {
        get { defaults.bool(forKey: "pirx.speaks") }
        nonmutating set { set(newValue, "speaks") }
    }

    /// Po przeczytanym pytaniu sam włącza mikrofon.
    var listensAfterQuestion: Bool {
        get { defaults.bool(forKey: "pirx.listensAfterQuestion") }
        nonmutating set { set(newValue, "listensAfterQuestion") }
    }

    /// Pracuje dalej pod spodem, gdy człowiek przejdzie do innej aplikacji.
    var worksBehind: Bool {
        get { defaults.object(forKey: "pirx.worksBehind") as? Bool ?? true }
        nonmutating set { set(newValue, "worksBehind") }
    }

    /// W nowym miejscu proponuje kalibrację.
    var offersMaps: Bool {
        get { defaults.object(forKey: "pirx.offersMaps") as? Bool ?? true }
        nonmutating set { set(newValue, "offersMaps") }
    }

    /// Zapisuje sobie wskazówki do aplikacji, w których szło pod górę.
    var learns: Bool {
        get { defaults.object(forKey: "pirx.learns") as? Bool ?? true }
        nonmutating set { set(newValue, "learns") }
    }

    /// Connectory z konta Claude: wszystkie znane i wybrane. Domyślnie żaden.
    var knownConnectors: [String] {
        get { defaults.stringArray(forKey: "pirx.knownConnectors") ?? [] }
        nonmutating set { set(newValue, "knownConnectors") }
    }
    var chosenConnectors: [String] {
        get { defaults.stringArray(forKey: "pirx.chosenConnectors") ?? [] }
        nonmutating set { set(newValue, "chosenConnectors") }
    }
    /// Własne dodatki: serwery MCP.
    var servers: [AddOns.Server] {
        get { defaults.data(forKey: "pirx.servers").flatMap { try? JSONDecoder().decode([AddOns.Server].self, from: $0) } ?? [] }
        nonmutating set { set(try? JSONEncoder().encode(newValue), "servers") }
    }

    /// Na start, dopóki ktoś nie zmieni listy.
    private static let examples = [
        SavedRequest(name: L("Streść"), text: L("Streść to, co jest w oknie na wierzchu, w trzech krótkich zdaniach.")),
        SavedRequest(name: L("Odpisz"), text: L("Przygotuj szkic odpowiedzi na tę wiadomość. Nie wysyłaj go.")),
        SavedRequest(name: L("Dzisiaj"), text: L("Otwórz Kalendarz i powiedz krótko, co mam dzisiaj.")),
    ]

    /// Całe polecenie, gdy ktoś wpisał jego nazwę; wielkość liter i polskie znaki nie mają znaczenia.
    func expanded(_ text: String) -> String {
        let said = foldedWords(text)
        if let same = saved.first(where: { !$0.text.isEmpty && !said.isEmpty && foldedWords($0.name) == said }) { return same.text }
        // „Faktura Nowak”: nazwa i to, co ma być w lukach.
        for item in saved where !item.text.isEmpty {
            if let values = Gaps.values(after: item.name, in: text, for: item.text), values.count == Gaps.names(in: item.text).count { return Gaps.fill(item.text, with: values) }
        }
        return text
    }

    func settings(_ kind: BrainKind) -> BrainSettings {
        BrainSettings(
            model: model(kind), about: about, isFast: kind == .codex && codexFast, searchesWeb: kind != .own && kind != .here && searchesWeb,
            addOns: kind == .claude ? AddOns(known: knownConnectors, chosen: chosenConnectors, servers: servers) : AddOns()
        )
    }

    /// nil: myśli silnik na tym Macu, który nie jest rozmówcą, tylko częścią Pirxa.
    func makeBrain(_ kind: BrainKind, socket: URL = AgentSocket.ownURL()) -> (any Brain)? {
        let settings: @Sendable () -> BrainSettings = { Prefs().settings(kind) }
        return switch kind {
        case .claude: ClaudeBrain(socket: socket, settings: settings)
        case .codex: CodexBrain(socket: socket, settings: settings)
        case .here: nil
        case .own: ApiBrain(socket: socket, place: { ApiBrain.Place(address: Prefs().ownAddress, key: ModelKey.read()) }, settings: settings)
        }
    }
}
