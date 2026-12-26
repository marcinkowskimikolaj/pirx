import Foundation
import Testing
@testable import PirxBar

@Suite struct SpeechEndTests {
    /// Szum i mowa jako głośniejszy szum: tyle widzi licznik głośności.
    private func sound(_ parts: [(seconds: Double, level: Float)]) -> [[Float]] {
        var state: UInt64 = 7
        func next() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Float(Int64(bitPattern: state) >> 40) / Float(1 << 23)
        }
        // Kawałkami jak z mikrofonu.
        return parts.flatMap { part in (0..<Int(part.seconds * 16000 / 700)).map { _ in (0..<700).map { _ in next() * part.level } } }
    }

    private func listen(_ parts: [(seconds: Double, level: Float)]) -> (verdict: SpeechEnd.Verdict, seconds: Double) {
        var end = SpeechEnd(), samples = 0
        for chunk in sound(parts) {
            samples += chunk.count
            let verdict = end.add(chunk)
            if verdict != .goesOn { return (verdict, Double(samples) / 16000) }
        }
        return (.goesOn, Double(samples) / 16000)
    }

    @Test("Kończy sekundę z kawałkiem po ostatnim słowie, w ciszy i w szumie", arguments: [Float(0.0005), 0.01])
    func ends(noise: Float) {
        // Przerwa w środku zdania nie kończy.
        let result = listen([(0.5, noise), (1.5, 0.2), (0.8, noise), (1, 0.2), (3, noise)])
        #expect(result.verdict == .ended && (4.9...5.4).contains(result.seconds), "\(result)")
    }

    @Test("Gdy nikt nic nie mówi, przestaje słuchać; stuknięcie to nie mowa")
    func givesUp() {
        #expect(listen([(1, 0.002), (0.06, 0.4), (8, 0.002)]).verdict == .nobodySpoke)
        #expect(listen([(2, 0.002), (30, 0.2)]).verdict == .goesOn)
    }
}
