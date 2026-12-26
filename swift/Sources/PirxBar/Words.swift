import Foundation
import PirxSession

// Zdania, które widzi człowiek. Silnik mówi po angielsku, pole po polsku.

func inQuotes(_ text: String, _ limit: Int = 60) -> String {
    let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return "„\(line.count > limit ? line.prefix(limit) + "…" : line)”"
}

extension ProposedAction {
    /// „Kliknij „Wyślij””, a jako pytanie „Kliknąć „Wyślij”?”
    func words(asking: Bool = false) -> String {
        func say(_ now: String, _ ask: String, _ what: String) -> String { asking ? "\(ask) \(what)?" : "\(now) \(what)" }
        switch kind {
        case .click where on != nil && label != nil:
            return on == true ? say("Wyłączam", "Wyłączyć", inQuotes(label ?? "")) : say("Włączam", "Włączyć", inQuotes(label ?? ""))
        case .click: return say("Klikam", "Kliknąć", inQuotes(label ?? "tutaj"))
        case .type: return say("Wpisuję", "Wpisać", inQuotes(text ?? ""))
        case .key: return say("Naciskam", "Nacisnąć", keys ?? "")
        case .open: return say("Otwieram", "Otworzyć", app ?? label ?? "aplikację")
        // A long address asks because it may carry something away: show all of it.
        case .openURL: return say("Otwieram", "Otworzyć", asking ? inQuotes(text ?? "", 400) : text.flatMap { URL(string: $0)?.host() } ?? "stronę")
        case .scroll: return direction == .up ? "Przewijam w górę" : "Przewijam w dół"
        case .drag: return asking ? "Przeciągnąć myszą?" : "Przeciągam"
        case .point, .highlight: return "Pokazuję"
        case .answer, .decline, .ask: return "Myślę"
        }
    }

    /// Napis na przycisku zgody: to samo słowo, co na ekranie, gdy jest krótkie.
    var yes: String {
        if kind == .click, let on { return on ? "Wyłącz" : "Włącz" }
        if kind == .click, let label, label.count <= 22 { return label }
        switch kind {
        case .type: return "Wpisz"
        case .key: return "Naciśnij"
        case .open, .openURL: return "Otwórz"
        default: return "Zgoda"
        }
    }
}

/// Dane narzędzia w wierszach „nazwa: wartość”, żeby było widać, co i do kogo.
func inputWords(_ json: String) -> String {
    guard let input = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] else { return "" }
    return input.sorted { $0.key < $1.key }.map { key, value in
        let text = value as? String ?? (try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .withoutEscapingSlashes]))
            .map { String(decoding: $0, as: UTF8.self) } ?? ""
        return "\(key): \(text.count > 1000 ? text.prefix(1000) + "…" : text)"
    }.joined(separator: "\n")
}

/// W kopii dla sesji z terminala: kto prosi, na przykład „Claude Code · strona”.
let guestName = CommandLine.arguments.firstIndex(of: "--gosc").flatMap { CommandLine.arguments.dropFirst($0 + 1).first }

func pauseWords(_ reason: String?) -> String {
    let reason = reason ?? ""
    if reason.contains("not in front") { return "Okno nie jest na wierzchu. Ruszę dalej, gdy do niego wrócisz." }
    if reason.contains("goes on when") { return "Używasz myszy. Ruszę dalej, gdy ją zostawisz." }
    return "Zatrzymane, teraz sterujesz Ty."
}

func problemWords(_ message: String) -> String {
    let known = [
        ("Input Monitoring", "Brakuje uprawnień macOS. Ikona w pasku menu › Uprawnienia."),
        ("screen walk failed", "Nie mogę odczytać okna. Sprawdź uprawnienia: ikona w pasku menu › Uprawnienia."),
        ("hardware input required", "Kliknij przycisk myszą albo gładzikiem."),
        ("click came from a program", "Kliknij przycisk myszą albo gładzikiem."),
    ]
    return known.first { message.contains($0.0) }?.1 ?? message
}
