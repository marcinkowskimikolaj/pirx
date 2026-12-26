import Testing
@testable import PirxBar

@Test("Zadanie obok zaczyna się od słowa „osobno”, reszta jest dopowiedzeniem", arguments: [
    ("Osobno: znajdź hotel w Rzymie", "Znajdź hotel w Rzymie"), ("równolegle policz faktury", "Policz faktury"), ("W międzyczasie, otwórz notatki", "Otwórz notatki"),
    ("Każdy plik osobno", nil), ("osobno", nil), ("Tylko te z grudnia", nil),
])
func besideRequests(text: String, request: String?) { #expect(Beside.request(in: text) == request) }

@Test("Skopiowanie tekstu z fragmentu nie pyta modelu", arguments: [("Skopiuj tekst", true), ("skopiuj", true), ("Skopiuj wykres do Numbers", false), ("Co tu jest napisane?", false)])
func copying(text: String, copies: Bool) { #expect(Fragment.asksToCopy(text) == copies) }
