import Foundation
import Testing
@testable import PirxBar

@MainActor @Suite struct GuideTests {
    @Test("The marker of a guide never shows, not even while it is being written", arguments: [
        ("Otwórz menu Plik. [DALEJ]", "Otwórz menu Plik."), ("Otwórz menu Plik.\n[DA", "Otwórz menu Plik."), ("Kliknij [Zapisz]", "Kliknij [Zapisz]"), ("Gotowe.", "Gotowe."),
    ])
    func marker(said: String, shown: String) { #expect(Guide.clean(said) == shown) }

    @Test("The question of the next step shows as what the person asked")
    func goal() {
        #expect(Guide.asked("Jak dodać podpis w Mailu?") == "Jak dodać podpis w Mailu?")
        #expect(Guide.asked("(Krok zrobiony. To mój ekran teraz. Prośba: Jak dodać podpis w Mailu?)") == "Jak dodać podpis w Mailu?")
        #expect(Guide.goesOn("Kliknij Plik. [DALEJ]") && !Guide.goesOn("To wszystko."))
    }

    @Test("The next step is asked for once the person has done this one, and a click elsewhere is mentioned")
    func goesOn() async throws {
        let guide = Guide()
        var asked: [String] = []
        guide.next = { asked.append($0) }
        let places = [CGRect(x: 100, y: 100, width: 50, height: 20)]
        guide.wait(for: "Jak dodać podpis?", places: places)
        // A key by itself is not a step.
        guide.did(click: nil, key: 0, places: places)
        try await Task.sleep(for: .seconds(1.3))
        #expect(asked.isEmpty && guide.isOn)
        guide.did(click: CGPoint(x: 110, y: 110), key: 0, places: places)
        try await Task.sleep(for: .seconds(1.3))
        #expect(asked.count == 1 && Guide.asked(asked[0]) == "Jak dodać podpis?" && !asked[0].contains("obok") && !guide.isOn)
        guide.wait(for: asked[0], places: places)
        guide.did(click: CGPoint(x: 600, y: 600), key: 0, places: places)
        try await Task.sleep(for: .seconds(1.3))
        #expect(asked.count == 2 && asked[1].contains("obok") && Guide.asked(asked[1]) == "Jak dodać podpis?")
        guide.stop()
        #expect(!guide.isOn)
    }

    @Test("A numbered note becomes a badge and its words", arguments: [
        ("1. Kliknij tu", "1", "Kliknij tu"), ("12) Dalej", "12", "Dalej"), ("Kliknij tu", nil, "Kliknij tu"), ("2026 rok", nil, "2026 rok"),
    ])
    func badges(note: String, number: String?, text: String) {
        let mark = MarkNote(note)
        #expect(mark.number == number && mark.text == text)
    }
}
