import Foundation
import Testing
@testable import PirxCore
@testable import PirxSession

@Suite struct LessonTests {
    private func control(_ role: String, _ label: String, value: String? = nil, on: Bool? = nil, namesakes: Int = 1, row: String? = nil, inPage: Bool = true) -> SeenControl {
        var element = Element(id: "", role: role, label: label, x: 0, y: 0, width: 10, height: 10, enabled: true)
        element.on = on
        return SeenControl(element: element, app: "b.r", appName: "Browser", value: value, namesakes: namesakes, row: row, isInPage: inPage, isInBrowser: true)
    }
    private func invoice() -> Lesson {
        var lesson = Lesson()
        lesson.shows("https://a.pl/f", app: "b.r", appName: "Browser")
        lesson.click(control("AXButton", "Nowa"))
        lesson.click(control("AXTextField", "Klient"))
        lesson.says("Now")
        lesson.says("Nowak")
        lesson.click(control("AXPopUpButton", "Termin", value: "7 dni"))
        lesson.press("down", app: "b.r", isBrowser: true)
        lesson.listSays("14 dni")
        lesson.click(control("AXCheckBox", "VAT", on: false))
        lesson.click(control("AXButton", "Wystaw"))
        lesson.finish()
        return lesson
    }

    @Test("What the person did becomes the steps a model would have taken")
    func steps() {
        let steps = invoice().steps
        #expect(steps.map(\.call.tool) == [.open, .click, .type, .set, .set, .click])
        #expect(steps[2].call.text == "Nowak" && steps[2].call.at == "all" && steps[3].call.value == "14 dni" && steps[4].call.value == "on")
        #expect(invoice().problem == nil)
    }

    @Test("A name with something that was typed in it leaves a gap", arguments: [
        ("Faktura Nowak", "Faktura", "Faktura {klient}"), ("Faktura dla nowak", "Faktura", "Faktura dla {klient}"), ("Wystaw", "Wystaw", "Wystaw"),
        ("Faktura Nowak 14 dni", "Faktura", "Faktura {klient} {termin}"),
    ])
    func naming(said: String, name: String, template: String) throws {
        let named = try #require(invoice().named(said))
        #expect(named.name == name && named.form.template == template)
        #expect(Recipe(request: "", start: nil, steps: invoice().steps).opened(for: named.form) != nil)
    }

    @Test("A file is called without its ending, and the next one is found with or without it")
    func files() throws {
        var lesson = Lesson()
        lesson.click(control("AXButton", "Archiwizuj", namesakes: 3, row: "Klient B"))
        lesson.chose(file: "raport styczen.txt", app: "b.r")
        let named = try #require(lesson.named("Dodaj raport styczen u Klient B")), open = try #require(Recipe(request: "", start: nil, steps: lesson.steps).opened(for: named.form))
        #expect(named.name == "Dodaj" && named.form.template == "Dodaj {plik} u {wiersz}" && open.steps[1].call.file == "{plik}.txt")
        for said in ["raport luty", "raport luty.txt"] { #expect(open.filled(with: ["plik": said, "wiersz": "Klient C"]).steps[1].call.file == "raport luty.txt") }
        #expect(Gaps.values(after: "Dodaj", in: "dodaj raport luty u Klient C", for: named.form.template + "\nKroki: kliknij {wiersz}") == ["plik": "raport luty", "wiersz": "Klient C"])
    }

    @Test("Only the value is no name") func noName() { #expect(invoice().named("Nowak") == nil) }

    @Test("A password, a button without a name and one of several are not kept")
    func problems() {
        var password = Lesson(), unnamed = Lesson(), several = Lesson(), inRow = Lesson()
        password.click(control(SECURE_TEXT_ROLE, "Hasło"))
        unnamed.click(control("AXButton", ""))
        several.click(control("AXButton", "Usuń", namesakes: 3))
        var file = Lesson()
        file.click(nil)
        file.chose(file: "/a/b.txt", app: "b.r")
        #expect(file.problem == .unnamed)
        inRow.click(control("AXButton", "Usuń", namesakes: 3, row: "Klient 5"))
        #expect(password.problem == .password && unnamed.problem == .unnamed && several.problem == .namesakes)
        #expect(inRow.problem == nil && inRow.steps[0].row == "Klient 5" && inRow.named("Usuń Klient 5")?.form.template == "Usuń {wiersz}")
    }

    @Test("Of the browser itself only where it leads to counts")
    func addresses() {
        var lesson = Lesson()
        lesson.shows("https://a.pl/", app: "b.r", appName: "Browser")
        lesson.press("cmd+t", app: "b.r", isBrowser: true)
        lesson.shows("chrome://newtab/", app: "b.r", appName: "Browser")
        lesson.click(control("AXTextField", "Pasek adresu", inPage: false))
        lesson.says("b.pl")
        lesson.press("return", app: "b.r", isBrowser: true)
        lesson.shows("https://b.pl/x", app: "b.r", appName: "Browser")
        lesson.click(control("AXLink", "Dalej"))
        lesson.shows("https://b.pl/y", app: "b.r", appName: "Browser")
        lesson.finish()
        #expect(lesson.steps.map(\.call.tool) == [.open, .click] && lesson.steps[0].call.url == "https://b.pl/x")
    }

    @Test("Return sends the field, and a text that only grew is added at its end")
    func fields() {
        var lesson = Lesson(), note = control("AXTextArea", "Notatka", value: "Było")
        note.isInBrowser = false
        lesson.click(control("AXTextField", "Szukaj"))
        lesson.says("lampa")
        lesson.press("return", app: "b.r", isBrowser: true)
        lesson.click(note)
        lesson.says("Było\ni jest")
        lesson.finish()
        #expect(lesson.steps.count == 2 && lesson.steps[0].call.submit == true && lesson.steps[1].call.at == "end" && lesson.steps[1].call.text == "\ni jest")
    }

    @Test("The document something was done in is opened first the next time")
    func documents() {
        var lesson = Lesson(), note = control("AXTextArea", "")
        (note.isInBrowser, note.isOnly, note.app) = (false, true, "t.e")
        lesson.isAt(document: "/a/lista.txt", app: "t.e", appName: "TextEdit")
        #expect(lesson.steps.isEmpty)
        lesson.enter(note)
        lesson.says("mleko")
        lesson.press("cmd+s", app: "t.e", isBrowser: false)
        #expect(lesson.steps.map(\.call.tool) == [.open, .type, .press] && lesson.steps[0].call.file == "/a/lista.txt")
        #expect(lesson.named("Dopisz mleko")?.form.template == "Dopisz {\(L("tekst"))}")
    }

    @Test("What could do harm the next time is not kept")
    func harm() {
        var card = Lesson(), middle = Lesson(), missed = Lesson(), note = control("AXTextArea", "Notatka", value: "Pierwszy. Drugi.")
        note.isInBrowser = false
        card.click(control("AXTextField", "Numer karty"))
        card.says("4111 1111 1111 1111")
        card.finish()
        middle.click(note)
        middle.says("Nowy. Pierwszy. Drugi.")
        middle.finish()
        missed.click(nil)
        missed.missedSomething()
        #expect(card.problem == .card && card.steps.isEmpty && middle.problem == .middle && middle.steps.isEmpty && missed.problem == .unnamed)
    }

    @Test("Quick clicks on a button are as many clicks, on a file they open it")
    func quickClicks() {
        var plus = Lesson(), file = Lesson(), tick = Lesson()
        plus.click(control("AXButton", "+"))
        for times in 2...5 { plus.again(times: times) }
        file.click(control("AXRow", "umowa.pdf"))
        file.again(times: 2)
        tick.click(control("AXCheckBox", "VAT", on: false))
        tick.again(times: 2)
        #expect(plus.steps.count == 5 && file.steps.count == 1 && file.steps[0].call.kind == "double" && tick.steps[0].call.value == "off")
    }

    @Test("What is copied from one field into another is copied anew each time")
    func copying() {
        var lesson = Lesson()
        lesson.click(control("AXTextField", "Od", value: "Anna"))
        lesson.copyAll(of: control("AXTextField", "Od", value: "Anna"), app: "b.r")
        lesson.click(control("AXTextField", "Do"))
        lesson.press("cmd+v", app: "b.r", isBrowser: true)
        lesson.says("Anna")
        lesson.finish()
        #expect(lesson.steps.map(\.call.tool) == [.click, .press, .press, .click, .press] && lesson.steps.last?.call.keys == "cmd+v")
    }

    @Test("The only one of a list remembers its row")
    func onlyRow() {
        var lesson = Lesson(), only = control("AXButton", "Usuń", row: "Klient 5")
        only.isInRow = true
        lesson.click(only)
        #expect(lesson.steps[0].row == "Klient 5")
    }

    @Test("A date as a page shows it", arguments: [("21.01.2027", "2027-01-21"), ("3.2.2027, 14:05", "2027-02-03 14:05"), ("09:30", "09:30"), ("2027-02-03", "2027-02-03"), ("__.01.2027", nil), ("1/2/2027, 02:05 PM", nil), ("03/04/2027", nil), ("12/25/2027", "2027-12-25"), ("25/12/2027", "2027-12-25")] as [(String, String?)])
    func dates(said: String, iso: String?) { #expect(Lesson.isoDate(said) == iso) }
}
