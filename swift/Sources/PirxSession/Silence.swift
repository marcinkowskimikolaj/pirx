import Foundation
import Network
import PirxCore
import os

// ---------------------------------------------------------------------------
// Silence — what the person sees while the model says nothing
//
// Without a network Claude Code tries again by itself for minutes, and tells
// nobody. "Myślę" would then be a lie.
// ---------------------------------------------------------------------------

enum Silence: Equatable {
    case offline, slow

    var words: String {
        switch self {
        case .offline: L("Nie ma internetu, czekam")
        case .slow: L("Model myśli dłużej niż zwykle")
        }
    }

    /// Asked only once it has been quiet for a while.
    static func after(seconds: Double, isOnline: Bool) -> Silence? { !isOnline && seconds >= 6 ? .offline : seconds >= 20 ? .slow : nil }

    /// One of them is enough: a provider can be down, or be another one than usual.
    static func isOnline(_ hosts: [String] = ["api.anthropic.com", "www.apple.com"], seconds: Double = 4) async -> Bool {
        await withCheckedContinuation { done in
            let isDone = OSAllocatedUnfairLock(initialState: false), queue = DispatchQueue(label: "pirx.online")
            let connections = hosts.map { NWConnection(host: .init($0), port: 443, using: .tcp) }
            let refused = OSAllocatedUnfairLock(initialState: Set<ObjectIdentifier>())
            let finish: @Sendable (Bool) -> Void = { isOnline in
                let isFirst = isDone.withLock { done in
                    defer { done = true }
                    return !done
                }
                guard isFirst else { return }
                done.resume(returning: isOnline)
                queue.async { connections.forEach { $0.cancel() } }
            }
            for connection in connections {
                connection.stateUpdateHandler = { state in
                    switch state {
                    case .ready: finish(true)
                    // It says at once that it has no way there.
                    case .waiting, .failed: if refused.withLock({ $0.insert(ObjectIdentifier(connection)); return $0.count }) == connections.count { finish(false) }
                    default: break
                    }
                }
                connection.start(queue: queue)
            }
            queue.asyncAfter(deadline: .now() + seconds) { finish(false) }
        }
    }
}

extension RealSession {
    /// Tell the person when the model is silent for long, until it says something again.
    func noticeSilence(_ turn: ClaudeTurn) {
        Task.detached(priority: .utility) { [weak self] in
            var said: Silence?
            while !turn.ended {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !turn.ended else { return }
                let quiet = (LiveClock.nowMs() - turn.heardAtMs) / 1000
                // A step, a question to the person and a pause are no silence of the model.
                guard quiet >= 6, turn.isWaitingForModel else { said = nil; continue }
                let now = Silence.after(seconds: quiet, isOnline: await Silence.isOnline())
                guard now != said, turn.isWaitingForModel, (LiveClock.nowMs() - turn.heardAtMs) / 1000 >= 6 else { continue }
                said = now
                self.send(.stepsUpdated(turn.steps + (now.map { [Step(title: $0.words, status: .current, detail: "brain")] } ?? [])))
            }
        }
    }
}
