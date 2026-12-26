import AVFoundation
import NaturalLanguage

/// Czyta odpowiedzi na głos, głosem z macOS, bez internetu.
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private let voice = AVSpeechSynthesizer()
    private var then: () -> Void = {}

    override init() {
        super.init()
        voice.delegate = self
    }

    /// `then`: gdy przeczyta do końca; przerwane czytanie tego nie robi.
    func say(_ text: String, then: @escaping () -> Void = {}) {
        stop()
        self.then = then
        // Adresy i znaczniki są do czytania oczami.
        let plain = text.replacing(/\[([^\]]+)\]\([^)]+\)/) { String($0.output.1) }.replacingOccurrences(of: "**", with: "")
        guard !plain.isEmpty else { return }
        let words = AVSpeechUtterance(string: plain)
        words.voice = Self.best(for: NLLanguageRecognizer.dominantLanguage(for: plain)?.rawValue ?? "pl")
        voice.speak(words)
    }

    func stop() {
        then = {}
        voice.stopSpeaking(at: .immediate)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            let then = then
            self.then = {}
            then()
        }
    }

    /// Najlepszy zainstalowany głos języka: głosy premium i rozszerzone brzmią dużo naturalniej.
    static func best(for language: String) -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(language) }.max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "pl-PL")
    }
}
