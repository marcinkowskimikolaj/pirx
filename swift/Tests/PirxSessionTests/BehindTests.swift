import Foundation
import Testing
@testable import PirxCore
@testable import PirxSession

@Test("Work behind the front app is asked for in words", arguments: [
    ("W tle posprzątaj skrzynkę", true), ("Znajdź fakturę w notatkach, w tle", true), ("do it in the background", true),
    ("Zmień kolor w tle slajdu", false), ("Usuń ludzi w tle zdjęcia", false), ("Otwórz notatki", false),
])
func behindWords(text: String, isAsked: Bool) { #expect(RealSession.asksForBehind(text) == isAsked) }

@Test("Card numbers are known by their check digit", arguments: [
    ("4111 1111 1111 1111", true), ("nr 5500-0000-0000-0004.", true), ("4111 1111 1111 1112", false),
    ("tel. 600 700 800", false), ("0000 0000 0000 0000", false), ("Faktura 2026/12/0001", false),
])
func cards(text: String, isCard: Bool) { #expect(holdsCardNumber(text) == isCard) }

@Test("A saved way is kept only when the model says so, and forgotten when asked")
func recipes() throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("przepisy-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: file) }
    let recipes = Recipes(file: file)
    #expect(Recipes.split("Zrobione.\nPOWTARZALNE") == ("Zrobione.", true))
    #expect(Recipes.split("To nie jest POWTARZALNE zadanie.") == ("To nie jest POWTARZALNE zadanie.", false))
    var call = AgentCall(tool: .click, client: "")
    call.risky = true
    recipes.keep(Recipe(request: "Wyślij raport", start: "com.apple.mail", steps: [.init(call: call, role: "AXButton", label: "Wyślij")]))
    // As it is said, whatever the case and the Polish letters.
    let found = try #require(recipes.recipe(for: "wyslij RAPORT"))
    #expect(found.steps[0].call.risky == true && found.steps[0].label == "Wyślij")
    recipes.forget("Wyślij raport")
    #expect(recipes.recipe(for: "Wyślij raport") == nil)
}

@Test("The same click in the same window is a loop from the fourth time on")
func loops() {
    let turn = ClaudeTurn()
    turn.noteShown("Window: A\n- [e1] button “Dalej”")
    #expect((1...3).map { _ in turn.isLoop("Click “Dalej”") } == [false, false, false])
    #expect(turn.isLoop("Click “Dalej”"))
    // The window says something else: the click did something.
    turn.noteShown("Window: B\n- [e1] button “Dalej”")
    #expect(!turn.isLoop("Click “Dalej”"))
}
