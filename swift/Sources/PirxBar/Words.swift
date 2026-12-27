import PirxCore
import Foundation
import PirxSession

// Zdania, które widzi człowiek. Silnik mówi po angielsku, pole po polsku.

func inQuotes(_ text: String, _ limit: Int = 60) -> String {
    let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return L("„\(line.count > limit ? line.prefix(limit) + "…" : line)”")
}

extension ProposedAction {
    /// „Kliknij „Wyślij””, a jako pytanie „Kliknąć „Wyślij”?”
    func words(asking: Bool = false) -> String {
        func say(_ now: String, _ ask: String, _ what: String) -> String { asking ? "\(ask) \(what)?" : "\(now) \(what)" }
        switch kind {
        case .click where on != nil && label != nil:
            return on == true ? say(L("Wyłączam"), L("Wyłączyć"), inQuotes(label ?? "")) : say(L("Włączam"), L("Włączyć"), inQuotes(label ?? ""))
        case .click: return say(L("Klikam"), L("Kliknąć"), inQuotes(label ?? L("tutaj")))
        case .type: return say(L("Wpisuję"), L("Wpisać"), inQuotes(text ?? ""))
        case .key: return say(L("Naciskam"), L("Nacisnąć"), keys ?? "")
        case .open: return say(L("Otwieram"), L("Otworzyć"), app ?? label ?? L("aplikację"))
        // A long address asks because it may carry something away: show all of it.
        case .openURL: return say(L("Otwieram"), L("Otworzyć"), asking ? inQuotes(text ?? "", 400) : text.flatMap { URL(string: $0)?.host() } ?? L("stronę"))
        case .scroll: return direction == .up ? L("Przewijam w górę") : L("Przewijam w dół")
        case .drag: return asking ? L("Przeciągnąć myszą?") : L("Przeciągam")
        case .point, .highlight: return L("Pokazuję")
        case .answer, .decline, .ask: return L("Myślę")
        }
    }

    /// Napis na przycisku zgody: to samo słowo, co na ekranie, gdy jest krótkie.
    var yes: String {
        if kind == .click, let on { return on ? L("Wyłącz") : L("Włącz") }
        if kind == .click, let label, label.count <= 22 { return label }
        switch kind {
        case .type: return L("Wpisz")
        case .key: return L("Naciśnij")
        case .open, .openURL: return L("Otwórz")
        default: return L("Zgoda")
        }
    }
}

/// Dane narzędzia w wierszach „nazwa: wartość”, żeby było widać, co i do kogo.
func inputWords(_ json: String) -> String {
    guard let input = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] else { return "" }
    return input.sorted { $0.key < $1.key }.map { key, value in
        let text = value as? String ?? (try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .withoutEscapingSlashes]))
            .map { String(decoding: $0, as: UTF8.self) } ?? ""
        let shown = text.count > 1000 ? text.prefix(1000) + "…" : text
        return key == "skrypt" ? shown : "\(key): \(shown)"
    }.joined(separator: "\n")
}

/// W kopii dla sesji z terminala: kto prosi, na przykład „Claude Code · strona”.
let guestName = CommandLine.arguments.firstIndex(of: "--gosc").flatMap { CommandLine.arguments.dropFirst($0 + 1).first }

func pauseWords(_ reason: String?) -> String {
    let reason = reason ?? ""
    if reason.contains("not in front") { return L("Okno nie jest na wierzchu. Ruszę dalej, gdy do niego wrócisz.") }
    if reason.contains("goes on when") { return L("Używasz myszy. Ruszę dalej, gdy ją zostawisz.") }
    return L("Zatrzymane, teraz sterujesz Ty.")
}

func problemWords(_ message: String) -> String {
    let known = [
        ("Input Monitoring", L("Włącz Pirxa w Ustawieniach systemowych › Prywatność i ochrona › Monitorowanie wejścia.")),
        ("screen walk failed", L("Nie mogę odczytać okna. Sprawdź dostęp w Konfiguracji, w części Zgody.")),
        ("hardware input required", L("Kliknij przycisk myszą albo gładzikiem.")),
        ("click came from a program", L("Kliknij przycisk myszą albo gładzikiem.")),
    ]
    return known.first { message.contains($0.0) }?.1 ?? message
}
