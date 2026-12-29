import AppKit
import Carbon.HIToolbox

/// Prowadzenie krok po kroku: Pirx pokazuje jeden krok, człowiek go robi, a następny pojawia się sam.
/// Pomysł z OpenClicky (MIT).
@MainActor
final class Guide {
    nonisolated static let marker = "[DALEJ]"
    nonisolated private static let opening = "(Krok zrobiony."
    static let maxSteps = 15

    private var monitor: Any?
    private var waiting: Task<Void, Never>?
    private var idle: Task<Void, Never>?
    private(set) var goal = ""
    private var steps = 0
    var isOn: Bool { monitor != nil }
    /// Pyta o następny krok.
    var next: (String) -> Void = { _ in }

    /// Odpowiedź bez znacznika, także wtedy, gdy dopiero się pisze.
    nonisolated static func clean(_ text: String) -> String {
        text.replacing(/\s*\[(D(A(L(E(J\]?)?)?)?)?)?\s*$/, with: "")
    }
    nonisolated static func goesOn(_ text: String) -> Bool { text.contains(marker) }
    /// O co człowiek prosił na początku; dalsze pytania zadaje Pirx sam.
    /// Dopisek dla modelu, który kończy cudze zadanie.
    nonisolated static let helped = "\n("
    nonisolated static func asked(_ request: String) -> String {
        if let note = request.range(of: helped + "Zaczął to inny model") { return String(request[..<note.lowerBound]) }
        return request.hasPrefix(opening) ? request.components(separatedBy: "Prośba: ").last.map { String($0.dropLast()) } ?? request : request
    }

    /// Czekaj, aż człowiek zrobi pokazany krok. `places`: zaznaczenia na ekranie.
    func wait(for request: String, places: [CGRect]) {
        let asked = Self.asked(request)
        if asked != goal { (goal, steps) = (asked, 0) }
        steps += 1
        stopWaiting()
        guard steps < Self.maxSteps else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .keyDown]) { [weak self] event in
            let isClick = event.type == .leftMouseDown, key = isClick ? 0 : Int(event.keyCode)
            let at = NSEvent.mouseLocation
            MainActor.assumeIsolated { self?.did(click: isClick ? at : nil, key: key, places: places) }
        }
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(120))
            if !Task.isCancelled { self?.stop() }
        }
    }

    func did(click: CGPoint?, key: Int, places: [CGRect]) {
        var note = ""
        let pause: Double
        if let click {
            // Menu albo okno potrzebuje chwili, żeby się otworzyć.
            pause = 1.0
            if !places.isEmpty, !places.contains(where: { $0.insetBy(dx: -60, dy: -60).contains(click) }) {
                note = " Kliknąłem jednak obok zaznaczenia: sprawdź, czy to było to, a jeśli nie, pokaż jeszcze raz."
            }
        } else if [kVK_Return, kVK_Tab, kVK_ANSI_KeypadEnter].contains(key) {
            pause = 1.0
        } else if waiting != nil {
            // Pisze w polu, w które przed chwilą kliknął.
            pause = 4
        } else { return }
        waiting?.cancel()
        waiting = Task { [weak self] in
            try? await Task.sleep(for: .seconds(pause))
            guard !Task.isCancelled, let self else { return }
            let goal = goal
            stopWaiting()
            next("\(Self.opening) To mój ekran teraz.\(note) Pokaż następny krok albo powiedz, że to już wszystko. Prośba: \(goal))")
        }
    }

    private func stopWaiting() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        waiting?.cancel()
        waiting = nil
        idle?.cancel()
    }

    func stop() {
        stopWaiting()
        goal = ""
    }
}
