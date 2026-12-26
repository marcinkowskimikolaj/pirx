import Foundation

/// Poznaje po głośności, że człowiek skończył mówić. Próg podnosi się z szumem pokoju.
struct SpeechEnd {
    enum Verdict: Equatable { case goesOn, ended, nobodySpoke }

    /// 30 ms przy 16 kHz.
    private static let frame = 480
    static let silence = 1.2, patience = 6.0
    private var rest: [Float] = []
    private var noise: Float?
    private var loudFrames = 0, quietFrames = 0, frames = 0
    private var hasSpoken: Bool { loudFrames >= 5 }

    mutating func add(_ samples: [Float]) -> Verdict {
        rest += samples
        while rest.count >= Self.frame {
            let level = (rest.prefix(Self.frame).reduce(0) { $0 + $1 * $1 } / Float(Self.frame)).squareRoot()
            rest.removeFirst(Self.frame)
            frames += 1
            // Szum to najcichsze, co słychać; rośnie powoli, gdy w pokoju robi się głośniej.
            noise = min(level, (noise ?? level) * 1.003)
            if level > max(0.006, (noise ?? 0) * 3) { (loudFrames, quietFrames) = (loudFrames + 1, 0) } else { quietFrames += 1 }
        }
        let second = 16000.0 / Double(Self.frame)
        if hasSpoken { return Double(quietFrames) / second >= Self.silence ? .ended : .goesOn }
        return Double(frames) / second >= Self.patience ? .nobodySpoke : .goesOn
    }
}
