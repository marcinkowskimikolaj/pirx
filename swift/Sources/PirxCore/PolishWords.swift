import Foundation

// ---------------------------------------------------------------------------
// Polish: the words the safety rules and the instant layer need
//
// Polish inflects, so words are compared by their beginnings, without
// diacritics: "Usuń", "usunąć" and "usun" are the same.
// ---------------------------------------------------------------------------

/// The words of `text`, lowercased and without Polish diacritics.
public func foldedWords(_ text: String) -> [String] {
    words(foldPolish(text))
}

/// "Wyślij Żółć" as "wyslij zolc".
public func foldPolish(_ text: String) -> String {
    // The ł has no decomposition, so diacritic folding leaves it alone.
    text.lowercased().replacingOccurrences(of: "ł", with: "l")
        .folding(options: .diacriticInsensitive, locale: nil)
}

private func says(_ said: [String], anyOf stems: [String], except: [String] = []) -> Bool {
    said.contains { word in
        stems.contains(where: word.hasPrefix) && !except.contains(where: word.hasPrefix)
    }
}

/// What cannot be taken back, or reaches other people or money.
private let irreversibleStems = [
    "usun", "usuw", "skasuj", "skasow", "kasuj", "kasow", "wymaz", "wyslij", "wyslac", "wyslan", "wysyl", "odeslij",
    "przeslij", "zaplac", "oplac", "kupuj", "kupic", "zakupic", "zakupuj", "zamow", "zamaw", "przelej", "przelew", "opublik",
    "publikuj", "zatwierd", "potwierd", "odinstal", "wylogu", "zakoncz", "porzuc", "nadpis", "wyczysc", "oprozni",
    "resetuj", "zresetuj", "formatuj", "sformatuj", "zarezerw", "rezerwuj", "subskryb", "zasubskryb", "podpisz",
    "opusc", "zrezygn", "wyplac", "wplac", "przywroc",
]
/// Names of folders and states: "Wysłane", "Usunięte", "Zakończone".
private let doneForms = [
    "zakonczyl", "wyslane", "wyslany", "wyslana", "wyslano", "usunieto", "usuniete", "usunieta", "usuniety", "zakonczon",
    "opublikowan", "zatwierdzon", "potwierdzon", "skasowan", "zarezerwowan", "zamowien",
    // Kinds of coffee makers, not transfers.
    "przelewow",
]
private let irreversibleWords: Set<String> = ["kup", "kosz", "kosza", "koszu", "zloz", "wyslanie", "place"]
private let irreversiblePhrases = ["do kasy", "odrzuc zmiany", "anuluj subskrypcj", "anuluj zamow", "uruchom ponownie"]

/// They look like one of those and are none: a date, a list, something that is undone.
private let ordinaryLabels: Set<String> = ["przeslij dalej", "przywroc", "cofnij wyslanie", "data zakonczenia", "zakoncz polaczenie", "przelewy"]

/// "Ile zapłacisz", "Jak usunąć konto": the heading of an answer, which opens with a click. What a dialog says is longer, or
/// ends with a question mark, and there the answer counts.
private func asksAbout(_ text: String, _ said: [String]) -> Bool {
    guard let first = said.first, (2...6).contains(said.count), !text.contains("?") else { return false }
    // "Jak wyżej, kup teraz" tells to do it.
    guard Set(said).isDisjoint(with: ["kup", "kupuj", "zaplac", "zamow", "zamawiam", "wyslij", "usun", "skasuj", "potwierdz", "zatwierdz", "place", "oplac", "przelej", "doladuj", "subskrybuj", "wykup", "teraz", "buy", "now", "order", "subscribe", "delete"]) else { return false }
    return ["ile", "jak", "kiedy", "gdzie", "dlaczego", "how", "when", "where", "why"].contains(first)
}

/// True when a control or a request in Polish names something irreversible.
public func isIrreversibleInPolish(_ text: String) -> Bool {
    let said = foldedWords(text)
    if asksAbout(text, said) { return false }
    if clearsFilters(said) || ordinaryLabels.contains(said.joined(separator: " ")) { return false }
    return said.contains(where: irreversibleWords.contains)
        || says(said, anyOf: irreversibleStems, except: doneForms)
        || irreversiblePhrases.contains { " \(said.joined(separator: " "))".contains(" \($0)") }
}

/// What a session of an agent asks about even in a task it was given: money leaves, or an account goes for good.
public func costsMoneyOrAccount(_ text: String) -> Bool {
    let said = foldedWords(text), line = " " + said.joined(separator: " ") + " "
    if asksAbout(text, said) { return false }
    // "Anuluj subskrypcję", "Cancel order": that ends a payment.
    if let first = said.first, says([first], anyOf: ["anuluj", "zrezygn", "wypisz", "cancel", "unsubscribe"]) { return false }
    // "Potwierdzenie płatności", "Historia zakupów": a mail or a page about it.
    if said.first != "potwierdzam", let first = said.first, says([first], anyOf: ["potwierdzeni", "histori", "status", "metod", "sposob", "szczegol", "tytul", "regulamin", "informacj", "moje", "lista", "zakupy", "platnosci", "history", "details", "receipt", "your"]) { return false }
    // "Złóż zamówienie", "Zamówienie z obowiązkiem zapłaty"; "Moje zamówienia" is a list.
    let orders = said.contains { $0.hasPrefix("zamowieni") } || !Set(said).isDisjoint(with: ["order", "bestellung", "commande", "pedido"])
    if orders, let first = said.first, says([first], anyOf: ["zloz", "sklada", "potwierd", "zatwierd", "akceptu", "zaakceptu", "finaliz", "sfinaliz", "realizuj", "zrealizuj", "wyslij", "zakoncz", "place", "confirm", "complete", "submit", "finish", "send"]) { return true }
    // "Płacę" without its marks is the English "place".
    if text.lowercased().split(whereSeparator: { !$0.isLetter }).contains(where: { $0.hasPrefix("płac") || $0.hasPrefix("płać") }) { return true }
    if !Set(said).isDisjoint(with: ["kaufen", "bezahlen", "bestellen", "zahlungspflichtig", "acheter", "payer", "commander", "comprar", "pagar", "acquista", "paga", "betalen"]) { return true }
    if says(said, anyOf: ["zaplac", "zaplat", "wykup", "doladuj", "oplac", "platn", "kupuj", "kupic", "zakup", "zamow", "zamaw", "przelej", "wplac", "wyplac", "subskryb", "zasubskryb", "purchas"], except: ["zamowieni"]) { return true }
    if !Set(said).isDisjoint(with: ["kup", "przelew", "pay", "payment", "buy", "checkout", "subscribe", "donate", "transfer"]) { return true }
    if ["do kasy", "order now", "start trial"].contains(where: { line.contains(" \($0) ") }) { return true }
    let removes = says(said, anyOf: ["usun", "usuw", "skasuj", "zamknij", "dezaktywuj", "delet", "close", "deactivat"])
    return removes && !Set(said).isDisjoint(with: ["konto", "konta", "account"])
}

/// "Wyczyść filtry" in a shop: they are set again with a click. "Usuń filtr" in a mail app deletes a rule.
private func clearsFilters(_ said: [String]) -> Bool {
    said.count <= 3 && said.contains("filtry") && says(said, anyOf: ["wyczysc", "usun", "skasuj", "resetuj", "zresetuj"])
}

/// What a label names in any language, without the Polish words that only look like it: "Wysłane", "Ekspresy przelewowe".
func namesRiskyAct(_ label: String) -> Bool {
    guard Language.namesRiskyAct(label), !clearsFilters(foldedWords(label)), !asksAbout(label, foldedWords(label)) else { return false }
    let rest = label.split(whereSeparator: \.isWhitespace).filter { word in !doneForms.contains { foldPolish(String(word)).hasPrefix($0) } }
    return Language.namesRiskyAct(rest.joined(separator: " "))
}

private let dialogStems = irreversibleStems + [
    "zastap", "zastep", "utrac", "strac", "trwale", "nieodwracaln", "cofn", "wymazan", "usuniet", "wyslan", "platnosc",
    "skasowan", "zamowien", "odrzuc", "wylacz", "kosz",
]

/// True when what a dialog says in Polish makes agreeing to it matter. It is
/// prose, so finished forms count too: "zostanie usunięty".
func isRiskyDialogInPolish(_ text: String) -> Bool {
    let said = foldedWords(text)
    // "koszyk" is a shopping basket and "koszt" a price.
    return says(said, anyOf: dialogStems, except: ["koszy", "koszt", "zakonczyl"]) || said.contains("kup")
        || said.joined(separator: " ").contains("uruchom ponownie")
}

/// The first word of a button that leaves things as they are.
let polishBackingOut: Set<String> = [
    "anuluj", "nie", "zachowaj", "wroc", "wstecz", "cofnij", "pozniej", "zapisz", "pomoc", "pokaz", "dowiedz", "pomin",
]
/// "Nie zachowuj": the one refusal that loses something.
let polishLosingWork: Set<String> = ["zachowuj", "zapisuj", "zachowaj", "zapisz"]

let polishHarmlessLabels: Set<String> = [
    "anuluj", "zamknij", "gotowe", "rozumiem", "nie teraz", "pozniej", "pomin", "wstecz", "wroc", "dalej", "nastepny",
    "nastepna", "kontynuuj", "szukaj", "wyszukaj",
]

private let grantStems = [
    "zezwol", "zezwal", "pozwol", "pozwal", "akceptuj", "zaakceptuj", "zgadzam", "zgoda", "autoryz", "udziel", "zaufaj",
    "ufaj", "przyznaj", "nadaj",
]

/// True for "Pozwól", "Zezwól zawsze", "Akceptuję"; false for "Nie pozwalaj".
func grantsInPolish(_ label: String) -> Bool {
    let said = foldedWords(label)
    return said.count <= 6 && said.first != "nie" && says(said, anyOf: grantStems)
}

/// "Akceptuj tylko niezbędne": the least a page lets anyone choose.
func takesTheLeast(_ label: String) -> Bool {
    let said = foldedWords(label)
    guard said.count <= 6, !says(said, anyOf: ["opcjonaln", "optional", "wszyst", "uprawnien", "dostep", "permission", "access"]) else { return false }
    // "Accept non-essential cookies" is the opposite.
    guard Set(said).isDisjoint(with: ["non", "nie", "not", "all", "i", "and", "oraz"]) else { return false }
    return !Set(said).isDisjoint(with: ["tylko", "only", "wylacznie", "jedynie"]) && says(said, anyOf: ["niezbedn", "konieczn", "necessary", "essential"])
}

/// The Polish half of `isUnaskedChange`: a default, a permission or an
/// installation the request does not mention.
func isUnaskedChangeInPolish(task: String, label: String) -> Bool {
    let said = foldedWords(label), asked = foldedWords(task)
    guard !said.isEmpty, said.count <= 6, said.first != "nie", !takesTheLeast(label) else { return false }
    let changes: [(label: [String], asked: [String])] = [
        (["domysln"], ["domysln"]),
        // "Akceptuję" alone says yes to what the person reads there.
        (said == ["akceptuje"] ? [] : grantStems, grantStems + ["dostep", "uprawnien"]),
        (["instaluj", "zainstaluj"], ["instal", "zainstal", "aktualiz", "zaktualiz"]),
    ]
    return changes.contains { says(said, anyOf: $0.label) && !says(asked, anyOf: $0.asked) }
}

// MARK: Quick commands

/// True when the rules would read `text` as a command said in another language
/// than English. Only `englishCommand` is sure enough to go without the model:
/// "wpisz odpowiedź do Anny" is no text to type.
public func isTranslatedCommand(_ text: String) -> Bool {
    let said = withoutOpening(text).trimmingCharacters(in: .whitespacesAndNewlines)
    return Language.inEnglish(said) != said
}

/// A short command in Polish as the English one the instant rules know; nil
/// for everything else, which Claude reads as it is.
public func englishCommand(_ text: String) -> String? {
    let said = foldedWords(text).filter { !["prosze", "teraz", "mi", "te", "ta", "ten", "to"].contains($0) }
    let phrase = said.joined(separator: " ")
    if let command = quickCommands[phrase] { return command }
    if let keys = polishKeys(text) { return "press \(keys)" }
    // Only in quotes: "wpisz odpowiedź do Anny" is a task, not a text.
    if let typed = text.wholeMatch(of: /\s*[Ww]pisz\s+[„"“](.{1,300})[”"“]\s*\.?\s*/) { return "type \(typed.output.1)" }
    guard let verb = said.first, said.count > 1, ["otworz", "uruchom", "odpal"].contains(verb) else { return nil }
    let name = said.dropFirst().joined(separator: " ")
    guard let app = AppIndex.shared.resolve(polishApps[name] ?? name).singleApp else { return nil }
    return "open \(app.name)"
}

private let quickCommands: [String: String] = {
    let forms: [(String, [String])] = [
        ("close tab", ["zamknij kartę", "zamknij zakładkę"]),
        ("new tab", ["nowa karta", "otwórz nową kartę", "nowa zakładka", "otwórz nową zakładkę"]),
        ("close window", ["zamknij okno"]),
        ("new window", ["nowe okno", "otwórz nowe okno"]),
        ("reload", ["odśwież", "odśwież stronę", "przeładuj", "przeładuj stronę"]),
        ("go back", ["wstecz", "wróć", "cofnij stronę", "poprzednia strona"]),
        ("go forward", ["dalej", "do przodu", "następna strona"]),
        ("scroll down", ["przewiń", "przewiń w dół", "przewiń niżej", "w dół", "niżej"]),
        ("scroll up", ["przewiń w górę", "przewiń wyżej", "w górę", "wyżej"]),
        ("scroll down by 1", ["przewiń trochę", "przewiń trochę w dół", "trochę w dół", "trochę niżej"]),
        ("scroll up by 1", ["przewiń trochę w górę", "trochę w górę", "trochę wyżej"]),
        ("scroll down by 2", ["strona w dół", "przewiń o stronę", "przewiń stronę", "przewiń stronę w dół", "przewiń o stronę w dół", "następny ekran"]),
        ("scroll up by 2", ["strona w górę", "przewiń stronę w górę", "przewiń o stronę w górę"]),
        ("again", ["jeszcze", "jeszcze raz", "jeszcze trochę", "dalej w dół", "więcej", "przewijaj dalej"]),
        ("next tab", ["następna karta", "następna zakładka", "kolejna karta", "przejdź do następnej karty"]),
        ("previous tab", ["poprzednia karta", "poprzednia zakładka", "przejdź do poprzedniej karty"]),
        ("zoom in", ["powiększ", "przybliż", "większe"]), ("zoom out", ["pomniejsz", "oddal", "mniejsze"]),
        ("actual size", ["normalny rozmiar", "rozmiar rzeczywisty"]),
        ("undo", ["cofnij"]), ("redo", ["ponów"]), ("copy", ["kopiuj", "skopiuj"]), ("paste", ["wklej"]),
        ("cut", ["wytnij"]), ("select all", ["zaznacz wszystko"]), ("save", ["zapisz"]), ("print", ["drukuj", "wydrukuj"]),
    ]
    return Dictionary(uniqueKeysWithValues: forms.flatMap { command, all in all.map { (foldPolish($0), command) } })
}()

/// "Naciśnij cmd+t", "wciśnij strzałkę w dół": the keys as the grammar takes them.
private func polishKeys(_ text: String) -> String? {
    guard let match = foldPolish(text).trimmingCharacters(in: CharacterSet(charactersIn: " .!")).wholeMatch(of: /(?:nacisnij|wcisnij|kliknij klawisz)\s+(.+)/) else { return nil }
    var keys = String(match.output.1)
    for (said, meant) in [
        ("strzalke w dol", "down"), ("strzalke w gore", "up"), ("strzalke w lewo", "left"), ("strzalke w prawo", "right"), ("spacje", "space"),
        ("enter", "return"), ("esc", "escape"), ("command", "cmd"), ("komende", "cmd"), (" plus ", "+"),
    ] where said != "esc" || keys.hasSuffix("esc") { keys = keys.replacingOccurrences(of: said, with: meant) }
    keys = keys.split(whereSeparator: { $0 == "+" || $0 == " " }).joined(separator: "+")
    // "Naciśnij Zapisz" is a button.
    return KeyCombo(machine: normalizeComboNotation(keys)).flatMap { $0.isPressable ? keys : nil }
}

/// Apple's apps under their Polish names, also as they are said after "otwórz".
private let polishApps: [String: String] = [
    "notatki": "notes", "poczte": "mail", "poczta": "mail", "kalendarz": "calendar", "wiadomosci": "messages",
    "przypomnienia": "reminders", "zdjecia": "photos", "muzyke": "music", "muzyka": "music", "mapy": "maps",
    "kontakty": "contacts", "kalkulator": "calculator", "ustawienia": "system settings",
    "ustawienia systemowe": "system settings", "podglad": "preview", "skroty": "shortcuts", "hasla": "passwords",
    "pogode": "weather", "pogoda": "weather", "zegar": "clock", "dyktafon": "voice memos", "przegladarke": "browser",
    "monitor aktywnosci": "activity monitor", "narzedzie dyskowe": "disk utility", "terminal": "terminal",
    "chrome": "google chrome",
]
