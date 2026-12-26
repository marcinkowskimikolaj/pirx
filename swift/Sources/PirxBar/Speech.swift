import PirxCore
import AVFoundation
import FluidAudio
import Foundation
import WhisperKit

/// Model rozpoznawania mowy, który działa na tym Macu, bez internetu.
enum SpeechModel: String, CaseIterable, Identifiable {
    case parakeet = "mac-parakeet", whisperTurbo = "mac-whisper-turbo", whisperSmall = "mac-whisper-small"

    var id: String { rawValue }
    var name: String {
        switch self {
        case .parakeet: "Parakeet v3"
        case .whisperTurbo: "Whisper large-v3 turbo"
        case .whisperSmall: "Whisper small"
        }
    }
    var note: String {
        switch self {
        case .parakeet: L("NVIDIA · najszybszy · 25 języków")
        case .whisperTurbo: L("OpenAI · najdokładniejszy po polsku")
        case .whisperSmall: L("OpenAI · najmniejszy, częściej się myli")
        }
    }
    var logo: String { self == .parakeet ? "logo-nvidia-color" : "logo-openai" }
    var megabytes: Int {
        switch self {
        case .parakeet: 470
        case .whisperTurbo: 600
        case .whisperSmall: 216
        }
    }
    /// Nazwa w repozytorium WhisperKit; nil dla Parakeeta.
    var whisper: String? {
        switch self {
        case .parakeet: nil
        case .whisperTurbo: "openai_whisper-large-v3-v20240930_626MB"
        case .whisperSmall: "openai_whisper-small_216MB"
        }
    }

    static let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Pirx/mowa")
    var folder: URL { Self.root.appendingPathComponent(rawValue) }
    /// Powstaje dopiero, gdy model się wczytał: przerwane pobieranie nie udaje gotowego.
    private var mark: URL { folder.appendingPathComponent("gotowe") }
    var isReady: Bool { FileManager.default.fileExists(atPath: mark.path) }
    /// Folder z plikami modelu, zapisany w znaczniku.
    var files: URL? { (try? String(contentsOf: mark, encoding: .utf8)).map(place) }
    /// Znacznik pamięta pełną ścieżkę, a folder danych zmienił kiedyś nazwę: liczy się to, co po nazwie modelu.
    func place(_ marked: String) -> URL {
        marked.range(of: "/mowa/\(rawValue)/").map { folder.appendingPathComponent(String(marked[$0.upperBound...])) } ?? URL(fileURLWithPath: marked)
    }
    func markReady(_ files: URL) throws { try files.path.write(to: mark, atomically: true, encoding: .utf8) }
    func delete() throws { try FileManager.default.removeItem(at: folder) }
}

/// Wczytany model. Jeden naraz.
actor SpeechEngine {
    static let shared = SpeechEngine()
    /// Używany tylko wewnątrz tego aktora.
    private enum Loaded: @unchecked Sendable { case parakeet(AsrManager), whisper(WhisperKit) }
    private var loaded: (model: SpeechModel, engine: Loaded)?
    private var loading: (model: SpeechModel, task: Task<Loaded, Error>)?

    func load(_ model: SpeechModel, from files: URL? = nil) async throws { _ = try await engine(model, files) }

    func unload(_ model: SpeechModel) { if loaded?.model == model { loaded = nil } }

    func text(of sound: [Float], _ model: SpeechModel) async throws -> String {
        // Krócej niż ćwierć sekundy albo cisza: modele wymyślają wtedy słowa.
        guard sound.count > 4000, let peak = sound.map(abs).max(), peak > 0.004 else { return "" }
        let isPolish = Locale.preferredLanguages.first?.hasPrefix("pl") == true
        let said: String
        switch try await engine(model, nil) {
        case .parakeet(let manager):
            var state = TdtDecoderState.make(decoderLayers: await manager.decoderLayerCount)
            // Krótkie nagranie dopełnia cisza.
            let padded = sound.count < 16000 ? sound + [Float](repeating: 0, count: 16000 - sound.count) : sound
            said = try await manager.transcribe(padded, decoderState: &state, language: isPolish ? .polish : nil).text
        case .whisper(let whisper):
            let options = DecodingOptions(
                task: .transcribe, language: isPolish ? "pl" : nil, temperature: 0, usePrefillPrompt: true, detectLanguage: !isPolish,
                skipSpecialTokens: true, withoutTimestamps: true
            )
            said = try await whisper.transcribe(audioArray: sound, decodeOptions: options).map(\.text).joined(separator: " ")
        }
        return said.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func engine(_ model: SpeechModel, _ files: URL?) async throws -> Loaded {
        if let loaded, loaded.model == model { return loaded.engine }
        if let loading, loading.model == model { return try await loading.task.value }
        guard let files = files ?? model.files else { throw CocoaError(.fileNoSuchFile) }
        let task = Task { () throws -> Loaded in
            if model.whisper != nil {
                return .whisper(try await WhisperKit(WhisperKitConfig(
                    downloadBase: model.folder, modelFolder: files.path, verbose: false, prewarm: true, load: true, download: true
                )))
            }
            let manager = AsrManager(config: .default)
            try await manager.loadModels(try await AsrModels.load(from: files, version: .v3))
            return .parakeet(manager)
        }
        loading = (model, task)
        defer { loading = nil }
        let engine = try await task.value
        loaded = (model, engine)
        return engine
    }
}

/// Pobieranie i usuwanie modeli.
@MainActor
final class SpeechStore: ObservableObject {
    static let shared = SpeechStore()
    enum Stage: Equatable { case downloading(Double), preparing, failed(String) }
    @Published private(set) var stages: [SpeechModel: Stage] = [:]
    private var tasks: [SpeechModel: Task<Void, Never>] = [:]
    /// Nowy model jest gotowy do użycia.
    var ready: (SpeechModel) -> Void = { _ in }

    func download(_ model: SpeechModel) {
        guard tasks[model] == nil else { return }
        stages[model] = .downloading(0)
        tasks[model] = Task { [weak self] in
            do {
                try FileManager.default.createDirectory(at: model.folder, withIntermediateDirectories: true)
                let report: @Sendable (Double) -> Void = { part in
                    Task { @MainActor in if case .downloading = SpeechStore.shared.stages[model] { SpeechStore.shared.stages[model] = .downloading(part) } }
                }
                let files: URL
                if let name = model.whisper {
                    files = try await WhisperKit.download(variant: name, downloadBase: model.folder) { report($0.fractionCompleted) }
                } else {
                    files = try await AsrModels.download(to: model.folder.appendingPathComponent("parakeet-tdt-0.6b-v3-coreml"), version: .v3) {
                        report($0.fractionCompleted)
                    }
                }
                try Task.checkCancellation()
                self?.stages[model] = .preparing
                try await SpeechEngine.shared.load(model, from: files)
                try Task.checkCancellation()
                try model.markReady(files)
                self?.stages[model] = nil
                self?.ready(model)
            } catch {
                self?.stages[model] = Task.isCancelled ? nil : .failed(L("Nie udało się pobrać. Sprawdź internet i miejsce na dysku."))
            }
            self?.tasks[model] = nil
        }
    }

    /// To, co już przyszło, zostaje: następne pobieranie idzie dalej od tego miejsca.
    func cancel(_ model: SpeechModel) {
        tasks[model]?.cancel()
        tasks[model] = nil
        stages[model] = nil
    }

    func delete(_ model: SpeechModel) {
        try? model.delete()
        Task { await SpeechEngine.shared.unload(model) }
        objectWillChange.send()
    }
}

/// Mikrofon jako 16 kHz mono, czyli tak, jak chcą modele.
final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var engine: AVAudioEngine?
    private var sound: [Float] = []
    private var end = SpeechEnd()
    /// Słyszy koniec wypowiedzi; potrzebne, gdy nikt nie trzyma klawisza.
    var heardEnd: (@Sendable (SpeechEnd.Verdict) -> Void)?

    func start() async throws {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw CocoaError(.userCancelled) }
        try Task.checkCancellation()
        let engine = AVAudioEngine(), input = engine.inputNode, from = input.outputFormat(forBus: 0)
        guard from.sampleRate > 0, let to = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false),
            let converter = AVAudioConverter(from: from, to: to)
        else { throw CocoaError(.featureUnsupported) }
        lock.withLock { (sound, end) = ([], SpeechEnd()) }
        input.installTap(onBus: 0, bufferSize: 2048, format: from) { [weak self] buffer, _ in
            let room = AVAudioFrameCount(Double(buffer.frameLength) * 16000 / from.sampleRate) + 32
            guard let out = AVAudioPCMBuffer(pcmFormat: to, frameCapacity: room) else { return }
            nonisolated(unsafe) var given = false
            converter.convert(to: out, error: nil) { _, status in
                status.pointee = given ? .noDataNow : .haveData
                defer { given = true }
                return given ? nil : buffer
            }
            guard let samples = out.floatChannelData?[0] else { return }
            let new = Array(UnsafeBufferPointer(start: samples, count: Int(out.frameLength)))
            // Dwie minuty wystarczą na polecenie.
            let verdict = self?.lock.withLock { () -> SpeechEnd.Verdict in
                guard let self else { return .goesOn }
                if self.sound.count < 16000 * 120 { self.sound += new }
                return self.end.add(new)
            }
            if let verdict, verdict != .goesOn { self?.heardEnd?(verdict) }
        }
        try engine.start()
        lock.withLock { self.engine = engine }
    }

    func stop() -> [Float] {
        lock.withLock {
            engine?.inputNode.removeTap(onBus: 0)
            engine?.stop()
            engine = nil
            defer { sound = [] }
            return sound
        }
    }

    func cancel() { _ = stop() }
}
