import PirxCore
import AppKit

/// Program do dyktowania, który wpisuje tekst tam, gdzie jest kursor.
///
/// Nowy da się dodać bez zmiany kodu: lista takich wpisów w
/// `~/Library/Application Support/Pirx/glos.json`.
struct VoiceConnector: Codable, Equatable {
    var id: String
    var name: String
    /// Po tym poznajemy, czy jest zainstalowany.
    var bundleId: String
    /// Adresy, które zaczynają i kończą słuchanie. Bez nich mówi się po
    /// swojemu, a podpowiedź przypomina jak.
    var start: URL?
    var stop: URL?
    var hint: String?

    static let builtIn = [
        VoiceConnector(
            id: "wispr", name: "Wispr Flow", bundleId: "com.electron.wispr-flow",
            start: URL(string: "wispr-flow://start-hands-free"), stop: URL(string: "wispr-flow://stop-hands-free")
        ),
        VoiceConnector(
            id: "claude", name: "Claude", bundleId: "com.anthropic.claudefordesktop", hint: L("Przytrzymaj prawy ⌘ i mów")
        ),
    ]

    /// Model na tym Macu, a nie osobny program.
    var model: SpeechModel? { SpeechModel(rawValue: id) }
    var canStart: Bool { start != nil || model != nil }
    var isRunning: Bool { model != nil || !NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).isEmpty }

    /// Włącz program w tle, bez zabierania klawiatury.
    @MainActor func launch() {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return }
        let quietly = NSWorkspace.OpenConfiguration()
        quietly.activates = false
        quietly.hides = true
        NSWorkspace.shared.openApplication(at: app, configuration: quietly)
    }

    static var fileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Pirx/glos.json")
    }

    static let empty = VoiceConnector(id: "", name: "", bundleId: "")

    /// Dodane przez użytkownika.
    static func own(file: URL = fileURL) -> [VoiceConnector] {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([VoiceConnector].self, from: $0) } ?? []
    }

    static func add(_ new: VoiceConnector, file: URL = fileURL) throws {
        try save(own(file: file).filter { $0.id != new.id } + [new], file: file)
    }

    static func remove(_ id: String, file: URL = fileURL) throws { try save(own(file: file).filter { $0.id != id }, file: file) }

    private static func save(_ all: [VoiceConnector], file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        try encoder.encode(all).write(to: file, options: .atomic)
    }

    /// Zainstalowane; wpis z pliku zastępuje wbudowany o tym samym `id`.
    static func available(
        file: URL = fileURL, ready: [SpeechModel] = SpeechModel.allCases.filter(\.isReady),
        isInstalled: (String) -> Bool = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
    ) -> [VoiceConnector] {
        let own = own(file: file)
        let models = ready.map { VoiceConnector(id: $0.rawValue, name: $0.name, bundleId: "") }
        return (own + builtIn.filter { known in !own.contains { $0.id == known.id } }).filter { isInstalled($0.bundleId) } + models
    }
}

/// Jedno dyktowanie: od „słucham” do gotowego tekstu w polu.
@MainActor
final class VoiceInput {
    enum Phase: Equatable { case off, listening, writing }

    private static let connectorKey = "pirx.voice", sendsKey = "pirx.voiceSends"
    private(set) var phase = Phase.off { didSet { if phase != oldValue { changed(phase) } } }
    var changed: (Phase) -> Void = { _ in }
    /// Tekst jest cały i można go wysłać.
    var finished: () -> Void = {}
    /// Model na tym Macu przepisał nagranie; nil: nic nie usłyszał albo nie może słuchać.
    var heard: (String?, String?) -> Void = { _, _ in }
    private let recorder = Recorder()
    private var recording: Task<Void, Never>?
    /// Podmieniane w testach.
    var open: (URL) -> Void = { url in
        let quietly = NSWorkspace.OpenConfiguration()
        // Pole musi zachować klawiaturę: tam trafi tekst.
        quietly.activates = false
        NSWorkspace.shared.open(url, configuration: quietly)
    }
    var settleTime = Duration.milliseconds(700)
    /// Po zakończeniu słuchania tekst przychodzi cały naraz.
    var pasteTime = Duration.milliseconds(150)
    var writeLimit = Duration.seconds(20)
    private var timer: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var connector: VoiceConnector? {
        get {
            let all = VoiceConnector.available(), chosen = defaults.string(forKey: Self.connectorKey)
            return chosen == "off" ? nil : all.first { $0.id == chosen } ?? all.first
        }
        set { defaults.set(newValue?.id ?? "off", forKey: Self.connectorKey) }
    }

    /// Wyślij polecenie od razu po podyktowaniu.
    var sendsAtOnce: Bool {
        get { defaults.object(forKey: Self.sendsKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Self.sendsKey) }
    }

    /// `untilSilence`: nikt nie trzyma klawisza, więc kończy cisza. Umieją to tylko modele na tym Macu.
    func start(_ connector: VoiceConnector, untilSilence: Bool = false) {
        guard phase == .off, connector.canStart else { return }
        recorder.heardEnd = nil
        if untilSilence {
            recorder.heardEnd = { [weak self] verdict in Task { @MainActor in self?.silence(verdict, connector) } }
        }
        phase = .listening
        if let url = connector.start { return open(url) }
        guard let model = connector.model else { return }
        recording = Task { [weak self] in
            // Wczytanie modelu biegnie razem z nagrywaniem.
            Task { try? await SpeechEngine.shared.load(model) }
            do { try await self?.recorder.start() } catch {
                self?.phase = .off
                self?.heard(nil, L("Pirx nie może słuchać. Włącz mikrofon w Ustawieniach systemowych."))
            }
        }
    }

    private func silence(_ verdict: SpeechEnd.Verdict, _ connector: VoiceConnector) {
        guard phase == .listening else { return }
        if verdict == .ended { stop(connector) } else { cancel() }
    }

    /// Koniec mówienia: program przepisuje i wkleja tekst.
    func stop(_ connector: VoiceConnector?) {
        guard phase == .listening else { return }
        phase = .writing
        if let url = connector?.stop { open(url) }
        if let model = connector?.model { return write(with: model) }
        wait(writeLimit) { $0.phase = .off }
    }

    /// Bez wklejania: Esc rozumie też sam program do dyktowania.
    func cancel() {
        timer?.cancel()
        recording?.cancel()
        recorder.cancel()
        phase = .off
    }

    private func write(with model: SpeechModel) {
        recording = Task { [weak self] in
            // Ostatnie słowo kończy się chwilę po puszczeniu klawisza.
            try? await Task.sleep(for: .milliseconds(150))
            guard let self, !Task.isCancelled, phase == .writing else { return }
            let sound = recorder.stop()
            var problem: String?
            var text = ""
            do { text = try await SpeechEngine.shared.text(of: sound, model) } catch { problem = L("Nie udało się przepisać nagrania.") }
            guard !Task.isCancelled, phase == .writing else { return }
            phase = .off
            heard(text.isEmpty ? nil : text, problem ?? (text.isEmpty ? L("Nic nie słyszę. Powtórz bliżej mikrofonu.") : nil))
            if !text.isEmpty, sendsAtOnce { finished() }
        }
    }

    /// W polu pojawił się tekst. Część programów wpisuje go po kawałku.
    func textChanged(isEmpty: Bool) {
        guard phase != .off, !isEmpty else { return }
        wait(phase == .writing ? pasteTime : settleTime) {
            $0.phase = .off
            if $0.sendsAtOnce { $0.finished() }
        }
    }

    private func wait(_ time: Duration, then act: @escaping (VoiceInput) -> Void) {
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: time)
            if !Task.isCancelled, let self { act(self) }
        }
    }
}
