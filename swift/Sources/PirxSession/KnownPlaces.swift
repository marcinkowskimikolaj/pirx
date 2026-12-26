import Foundation

/// Short ways that hold for everybody, in apps and sites many people use. Only
/// documented addresses and shortcuts; what is particular to one Mac is
/// learned by calibration and hints.
public enum KnownPlaces {
    /// By the key of an `AppPlace`: a host, or the bundle id of an app.
    static let ways: [String: String] = [
        "mail.google.com": "Szukanie: jeden type w pole wyszukiwania z submit=true. Działa in:inbox, category:promotions, category:social, from:, older_than:30d, is:unread, has:attachment, a minus wyklucza. "
            + "Zaznacz wszystko: pole wyboru nad listą; gdy wyników jest więcej niż strona, nad listą pojawia się link, który zaznacza wszystkie.",
        "calendar.google.com": "Nowe wydarzenie z wypełnionymi polami: open z url https://calendar.google.com/calendar/render?action=TEMPLATE&text=TYTUŁ&dates=20260131T100000/20260131T110000&details=OPIS&location=MIEJSCE, potem zapisanie.",
        "docs.google.com": "Dowolne polecenie z menu: ⌥/ i jego nazwa. Treść dokumentu jest rysowana, więc gdy look jej nie pokazuje, zrób zrzut ekranu.",
        "www.google.com": "Trasa: open z url https://www.google.com/maps/dir/?api=1&origin=SKĄD&destination=DOKĄD&travelmode=transit (też driving, walking, bicycling). Miejsce: https://www.google.com/maps/search/?api=1&query=CO.",
        "www.youtube.com": "Szukanie: open z url https://www.youtube.com/results?search_query=CO.",
        "com.tinyspeck.slackmacgap": "Do osoby albo kanału: ⌘K, wpisz nazwę, return.",
        "notion.id": "Do strony: ⌘P, wpisz nazwę, return.",
        "com.microsoft.VSCode": "Dowolne polecenie: ⇧⌘P i jego nazwa. Plik: ⌘P i jego nazwa.",
        "md.obsidian": "Notatka: ⌘O i jej nazwa. Dowolne polecenie: ⌘P i jego nazwa.",
        "org.mozilla.thunderbird": "Szukanie we wszystkim: ⌘K i słowa. Filtr bieżącego folderu: ⇧⌘K i słowa.",
        "com.apple.finder": "Folder o znanej ścieżce: ⇧⌘G, wpisz ścieżkę, return. Pliki zmieniaj, przenoś i twórz przez script.",
        "com.apple.mail": "Szukanie: ⌥⌘F i słowa. Reguły i foldery przez script tylko do odczytu; przenoszenie i usuwanie na ekranie.",
    ]

    /// For the person: which these are.
    public static let names = ["Gmail", "Google Calendar", "Google Docs", "Google Maps", "YouTube", "Slack", "Notion", "VS Code", "Obsidian", "Thunderbird", "Finder", "Mail"]

    static func words(for key: String?) -> String {
        key.flatMap { ways[$0] }.map { "\n\nZnana droga w tym miejscu: " + $0 } ?? ""
    }
}
