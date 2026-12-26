import Testing

@testable import PirxCore

@Test("Short Polish commands become the instant ones", arguments: [
    ("Zamknij kartę", "close tab"), ("zamknij karte", "close tab"), ("Przewiń w dół", "scroll down"),
    ("odśwież stronę", "reload"), ("Cofnij", "undo"), ("Otwórz Notatki", "open Notes"), ("otwórz pocztę", "open Mail"),
    ("uruchom kalkulator", "open Calculator"), ("Następna karta", "next tab"), ("jeszcze trochę", "again"), ("strona w dół", "scroll down by 2"),
    ("powiększ", "zoom in"), ("Naciśnij cmd+t", "press cmd+t"), ("naciśnij Enter", "press return"), ("wciśnij strzałkę w dół", "press down"),
    ("naciśnij esc", "press escape"), ("Wpisz „Dzień dobry”", "type Dzień dobry"), ("Otwórz ustawienia systemowe", "open System Settings"),
])
func polishCommands(said: String, meant: String) { #expect(englishCommand(said) == meant) }

@Test("Everything longer is left to Claude", arguments: [
    "otwórz notatki i dopisz mleko", "zamknij kartę z fakturą", "włącz muzykę", "otwórz ostatni mail od Oli", "co to jest?", "naciśnij Zapisz", "wpisz odpowiedź do Anny", "powiększ zdjęcie", "następna karta z fakturą",
])
func longerRequests(said: String) { #expect(englishCommand(said) == nil) }

@Test("The rules' own reading of Polish does not go around the model", arguments: ["Wpisz Hasło=tajne", "Proszę, wpisz odpowiedź do Anny", "znajdź fakturę", "zamknij Safari"])
func translated(said: String) { #expect(isTranslatedCommand(said) && englishCommand(said) == nil) }
