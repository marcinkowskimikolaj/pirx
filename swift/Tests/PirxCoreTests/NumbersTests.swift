import CoreGraphics
import Testing
@testable import PirxCore

@Suite struct NumbersTests {
    @Test(arguments: [("7", 7), ("Kliknij 12.", 12), ("numer siedem", 7), ("click number three", 3), ("nr 40", 40), ("dwadzieścia jeden", 21), ("click twenty one", 21)] as [(String, Int)])
    func aNumberAlone(text: String, number: Int) { #expect(Numbers.said(in: text) == number) }

    @Test(arguments: ["0", "100", "7 razy", "kliknij 7 dni", "kliknij", "ustaw 7", "", "dwa pliki"]) func isNoNumber(text: String) { #expect(Numbers.said(in: text) == nil) }

    @Test func theyAreAskedFor() {
        #expect(Numbers.asksToShow("Pokaż numery") && Numbers.asksToShow("show numbers"))
        #expect(!Numbers.asksToShow("pokaż numery faktur"))
    }

    private func element(_ role: String, _ x: Double, _ y: Double, enabled: Bool = true) -> Element {
        Element(id: "", role: role, label: "\(x) \(y)", x: x, y: y, width: 40, height: 20, enabled: enabled)
    }

    @Test func rowByRowAndOnlyWhatCanBeClicked() {
        let all = [
            element("AXButton", 200, 12), element("AXButton", 10, 10), element("AXStaticText", 60, 10), element("AXLink", 10, 100), element("AXButton", 10, 10),
            element("AXButton", 10, 900), element("AXButton", 90, 100, enabled: false),
        ]
        #expect(Numbers.controls(in: all, frame: CGRect(x: 0, y: 0, width: 400, height: 400)).map(\.label) == ["10.0 10.0", "200.0 12.0", "10.0 100.0"])
    }
}
