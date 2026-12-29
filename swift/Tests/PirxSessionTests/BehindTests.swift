import Foundation
import Testing
@testable import PirxCore
@testable import PirxSession

@Test("Work behind the front app is asked for in words", arguments: [
    ("W tle posprzątaj skrzynkę", true), ("Znajdź fakturę w notatkach, w tle", true), ("do it in the background", true),
    ("Zmień kolor w tle slajdu", false), ("Usuń ludzi w tle zdjęcia", false), ("Otwórz notatki", false),
])
func behindWords(text: String, isAsked: Bool) { #expect(RealSession.asksForBehind(text) == isAsked) }

@Test("A window counts as hidden only when others cover all of it that is on a screen")
func hiddenWindows() {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900), window = CGRect(x: 400, y: 60, width: 800, height: 700)
    let full = CGRect(x: 0, y: 30, width: 1440, height: 806)
    #expect(Behind.isHidden(window, under: [full], on: [screen]))
    #expect(!Behind.isHidden(window, under: [], on: [screen]) && !Behind.isHidden(window, under: [CGRect(x: 0, y: 30, width: 1100, height: 806)], on: [screen]))
    // Its end lies under the Dock, where the one in front does not reach.
    #expect(!Behind.isHidden(window.offsetBy(dx: 0, dy: 116), under: [full], on: [screen]))
    #expect(Behind.isHidden(window, under: [CGRect(x: 0, y: 0, width: 800, height: 900), CGRect(x: 790, y: 0, width: 650, height: 900)], on: [screen]))
    // What sticks out past the screen nobody sees.
    #expect(Behind.isHidden(CGRect(x: 1000, y: 100, width: 900, height: 500), under: [full], on: [screen]))
}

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

@Test("A window that says the same as before is told from one that has changed, whatever its picture adds")
func sameWindow() {
    let turn = ClaudeTurn(), page = "Window: A\n- [e1] button “Szukaj”"
    #expect(!turn.isSame(page))
    turn.noteShown(page + "\n" + PICTURE_WORDS + ", top to bottom (click by id):\n- [e2] “Szukaj”")
    #expect(turn.isSame(page))
    #expect(!turn.isSame(page + "\n12 lotów"))
    #expect(!turn.isSame(page + "\n" + PICTURE_WORDS + ", top to bottom (click by id):\n- [e2] “12 lotów”"))
}

@Test("Long work is looked at before it is called done, once")
func unreadEnd() {
    let turn = ClaudeTurn()
    for _ in 1..<ClaudeTurn.longWork { turn.noteActed() }
    #expect(turn.endsUnread() == nil)
    turn.noteActed()
    turn.noteActed(false)
    #expect(turn.endsUnread() == nil)
    turn.noteActed()
    #expect(turn.endsUnread() == ClaudeTurn.longWork + 1)
    #expect(turn.endsUnread() == nil)
}

@Test("The same button may be used again for the next file")
func nextFile() {
    let turn = ClaudeTurn()
    turn.noteShown("Window: A")
    for _ in 0..<3 { #expect(!turn.isLoop("Click “Dodaj”")) }
    turn.forgetTries()
    #expect(!turn.isLoop("Click “Dodaj”"))
}
