import Foundation
import PirxCore

/// "Najpierw pokaż: posprzątaj skrzynkę": the model looks and says what it would do. The steps wait for the person's word.
public enum PlanFirst {
    /// What is to be planned; nil for any other request.
    public static func task(in text: String) -> String? {
        text.wholeMatch(of: /\s*(?:najpierw (?:pokaż|powiedz|napisz)(?:,? co (?:zrobisz|chcesz zrobić))?|zaplanuj|pokaż plan|first (?:show|tell) me(?: what you (?:would|will) do)?|show me first(?: what you (?:would|will) do)?|plan first|make a plan)\s*[:,]\s*(.{3,})/.ignoresCase().dotMatchesNewlines()).map { $0.output.1.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    /// The word to go on, said after a plan.
    public static func isGo(_ text: String) -> Bool {
        ["tak", "zrob to", "zrob", "ok", "okej", "dalej", "dobrze", "dzialaj", "zaczynaj", "yes", "do it", "go", "go ahead", "go on"].contains(foldedWords(text).joined(separator: " "))
    }

    public static func go(on task: String) -> String { L("Zrób teraz to, co zaplanowałeś: \(task)") }

    static let allowed: Set<AgentCall.Tool> = [.look, .screenshot, .files, .wait, .done, .connect]
    static let refusal = "The person wants to see the plan first, so nothing may be done yet. Look, then answer with the plan."
    static let question = """


        Użytkownik chce NAJPIERW ZOBACZYĆ PLAN. Niczego teraz nie klikaj, nie wpisuj i nie otwieraj: wolno Ci tylko patrzeć (look, files, screenshot). Rozejrzyj się tyle, ile trzeba, \
        i odpowiedz ponumerowaną listą od 2 do 8 krótkich kroków w jego języku: co dokładnie zrobisz, na czym (nazwy, liczby) i czego nie da się cofnąć. \
        Jeśli czegoś nie wiesz, napisz to w ostatnim wierszu jako jedno pytanie. Nie pytaj, czy zacząć: o to zapyta Pirx.
        """
}
