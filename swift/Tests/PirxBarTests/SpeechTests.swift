import AVFoundation
import Foundation
import Testing

@testable import PirxBar

@Suite struct SpeechTests {
    /// Głos systemowy jako 16 kHz mono.
    private func say(_ text: String) throws -> [Float] {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: file) }
        let process = try Process.run(URL(fileURLWithPath: "/usr/bin/say"), arguments: ["-v", "Zosia", "-o", file.path, "--data-format=LEI16@16000", text])
        process.waitUntilExit()
        let audio = try AVAudioFile(forReading: file, commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: AVAudioFrameCount(audio.length)))
        try audio.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }

    @Test("Model przeniesiony razem z folderem danych jest dalej na miejscu")
    func movedModel() {
        let files = SpeechModel.parakeet.place("/Users/ktos/Library/Application Support/Dawna/mowa/mac-parakeet/parakeet-v3")
        #expect(files == SpeechModel.parakeet.folder.appendingPathComponent("parakeet-v3"))
    }

    @Test(.enabled(if: SpeechModel.parakeet.isReady, "model nie jest pobrany"))
    func polishSpeechBecomesText() async throws {
        let text = try await SpeechEngine.shared.text(of: say("Otwórz kalendarz i powiedz mi, co mam jutro po południu."), .parakeet).lowercased()
        #expect(text.contains("otwórz kalendarz") && text.contains("jutro po południu"), "\(text)")
        let short = try await SpeechEngine.shared.text(of: say("Zatrzymaj."), .parakeet).lowercased()
        #expect(short.contains("zatrzymaj"), "\(short)")
    }

    @Test func silenceIsNoRequest() async throws {
        #expect(try await SpeechEngine.shared.text(of: [Float](repeating: 0, count: 32000), .parakeet) == "")
        #expect(try await SpeechEngine.shared.text(of: [], .parakeet) == "")
    }

    @MainActor @Test func aModelIsOfferedOnlyWhenReady() {
        let offered = VoiceConnector.available(isInstalled: { _ in false }).compactMap(\.model)
        #expect(offered == SpeechModel.allCases.filter(\.isReady))
        #expect(VoiceConnector(id: "mac-parakeet", name: "", bundleId: "").canStart)
        #expect(!VoiceConnector(id: "claude", name: "", bundleId: "").canStart)
    }
}
