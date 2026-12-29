import Foundation
import Testing
@testable import PirxBar

@Suite struct EverydayTests {
    @Test("Drobiazgi rozpoznane z mowy", arguments: [
        ("Głośniej!", Everyday.volume(by: 12)), ("Ustaw głośność na 30%", .volumeTo(30)), ("wycisz", .mute(true)), ("Następny utwór", .media(.next)),
        ("okno w lewo proszę", .window(.left)), ("Zablokuj ekran", .lock), ("Zapamiętaj, że moja firma to Orbita", .remember("moja firma to Orbita")),
    ])
    func parsing(text: String, command: Everyday) { #expect(Everyday.parse(text) == command) }

    @Test("Reszta idzie do modelu", arguments: ["Głośność 300", "Wycisz wątek od Anny", "Przypomnij mi o herbacie", "Zrób zrzut tego wykresu i wyślij", "Pauza obiadowa o 12", "Zapamiętaj ten adres", "Zapamiętaj dane z tej strony i wpisz je do Notatek"])
    func others(text: String) { #expect(Everyday.parse(text) == nil) }

    @Test("Przypomnienie o swojej porze") func reminders() {
        #expect(Everyday.reminder("Przypomnij mi o herbacie") == .remind("o herbacie") && Everyday.reminder("Otwórz pocztę") == nil)
    }

    @Test("Połowy okna razem zajmują cały ekran, a środek nie wychodzi poza niego") func frames() {
        let room = CGRect(x: 0, y: 25, width: 1441, height: 800), size = CGSize(width: 2000, height: 400)
        let left = Everyday.frame(.left, of: size, in: room), right = Everyday.frame(.right, of: size, in: room)
        #expect(left.maxX == right.minX && left.union(right) == room)
        #expect(room.contains(Everyday.frame(.middle, of: size, in: room)))
    }

    @Test("Zapamiętany fakt dochodzi do tego, co już wiadomo") @MainActor func remembers() async {
        let prefs = Prefs(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + "pirx.test.\(UUID().uuidString)")!)
        prefs.about = "Mam psa."
        _ = await Everyday.remember("wolę krótkie odpowiedzi").run(prefs)
        #expect(prefs.about == "Mam psa.\nWolę krótkie odpowiedzi")
    }
}

@MainActor @Suite struct LinkTests {
    @Test("A link only gives the text for the field", arguments: [
        ("pirx://ask?text=Otw%C3%B3rz%20Notatki", "Otwórz Notatki"), ("pirx://ask?text=a%0Ab", "a b"), ("pirx://run?text=x", nil), ("pirx://ask", nil), ("https://ask?text=x", nil),
    ] as [(String, String?)])
    func link(address: String, text: String?) { #expect(AppDelegate.request(in: URL(string: address)!) == text) }
}
