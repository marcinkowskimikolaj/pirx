import Foundation
import Testing

@testable import PirxSession

@Suite struct AppHintsTests {
    @Test func keepsShortNewestHintsPerApp() {
        let hints = AppHints(file: FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json"))
        for said in ["NIC", "a\nb to jest dłuższe zdanie", String(repeating: "x", count: 300), "Wejdź na http://a.example po więcej"] {
            hints.add(said, app: "Numbers", bundleId: "n")
        }
        #expect(hints.all.isEmpty && hints.words(for: "n") == "")
        for number in 1...8 { hints.add("Wskazówka z numerem \(number).", app: "Numbers", bundleId: "n") }
        hints.add("Wskazówka z numerem 8.", app: "Numbers", bundleId: "n")
        hints.add("Zupełnie inna wskazówka.", app: "Mail", bundleId: "m")
        #expect(hints.all.filter { $0.bundleId == "n" }.map(\.text) == (3...8).map { "Wskazówka z numerem \($0)." })
        #expect(hints.words(for: "n") == "", "nothing counts before the person kept it")
        for hint in hints.all { hints.keep(hint.id) }
        #expect(hints.words(for: "n").contains("numerem 8") && !hints.words(for: "n").contains("inna"))
        hints.remove(hints.all.last!.id)
        #expect(hints.words(for: "m") == "" && hints.words(for: nil) == "")
    }

    @Test func aBrowserTeachesNothing() {
        #expect(!AppHints.mayLearn(from: "com.apple.Safari"))
        #expect(AppHints.mayLearn(from: "com.apple.finder"))
    }
}

@Suite struct TypedTextTests {
    @Test func theEndOfTheTextMustBeInTheField() {
        #expect(AXActions.stands("\nKupić kawę.", in: "Spotkanie w czwartek.\n\nZabrać umowę.\n\n\n") == .part)
        #expect(AXActions.stands("\nKupić kawę.", in: "Zabrać umowę.\n\nKupić\u{a0}kawę.") == .whole)
        #expect(!AXActions.isAll("845", of: "1845") && AXActions.isAll("845", of: "845 "))
        #expect(AXActions.stands("600100200", in: "600 100 200") == .whole && AXActions.stands("\"tak\"", in: "„Tak”") == .whole && AXActions.stands("…", in: "") == .whole)
        // As an editor on Reddit left it: the end is there, in the middle of a sentence.
        #expect(AXActions.stands("complains if a part hung or crashed. It left me an 18 to be suspicious of.", in: "complains if a part an 18 to be suspicious of. hung or crashed. It left me") == .changed)
    }
}

@Test("Only the person's own files are offered, not what programs keep")
func personsFiles() {
    let home = NSHomeDirectory()
    #expect(FileSearch.isOfThePerson("\(home)/Documents/Umowa.pdf") && FileSearch.isOfThePerson("/Volumes/Dysk/a.txt") && FileSearch.isOfThePerson("\(home)/Library/CloudStorage/Dysk/a.txt"))
    for path in ["\(home)/Library/Caches/a", "\(home)/Projekt/node_modules/a.js", "\(home)/.ssh/config", "/etc/hosts", "\(home)/Apps/X.app/Contents/a",
        "\(home)/Library", "\(home)/library/Messages/chat.db", "/Volumes/Kopia/Users/x/Library/Cookies/a", "\(home)/PROJEKT/Node_Modules/a.js"] {
        #expect(!FileSearch.isOfThePerson(path), "\(path)")
    }
}

@Test("Documents may be opened, programs may not")
func documents() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("doc-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    func isDocument(_ name: String) throws -> Bool {
        let file = folder.appendingPathComponent(name)
        try Data("x".utf8).write(to: file)
        return FileSearch.isDocument(file)
    }
    for name in ["a.txt", "a.pdf", "a.docx", "a.numbers", "a.png"] { #expect(try isDocument(name), "\(name)") }
    for name in ["a.command", "a.sh", "a.py", "a.scpt", "a.dmg", "a.html", "a.pkg", "a.terminal", "a"] { #expect(try !isDocument(name), "\(name)") }
    #expect(FileSearch.isDocument(folder) && !FileSearch.isDocument(URL(fileURLWithPath: "/System/Applications/Calculator.app")))
}

@Test("The result goes to the clipboard only when that is asked for")
func toClipboard() {
    #expect(asksForClipboard("Przetłumacz to i daj do schowka") && !asksForClipboard("Przetłumacz to, co mam w schowku"))
}

@Test("Files are found by the words of their name", arguments: [
    ("Umowa najmu – zielona.PDF", "zielona umowa", true), ("Żółć i raport.docx", "zolc", true), ("faktura_2026-12.pdf", ".pdf", true), ("pdf notatki.txt", ".pdf", false), ("Umowa.pdf", "umowa najmu", false),
])
func fileNames(file: String, name: String, isFound: Bool) { #expect(FileSearch.matches(file, name) == isFound) }

@Test("The clipboard is read only when it is meant", arguments: [
    ("Przetłumacz to, co mam w schowku", true), ("Wklej schowek do notatki", true), ("Schowaj wszystkie okna", false), ("Streść to i daj do schowka", false), ("Popraw tekst ze schowka i daj do schowka", true),
])
func clipboardIsMeant(text: String, isMeant: Bool) { #expect(givesClipboard(text) == isMeant) }

@Test("The app a request works in", arguments: [
    ("W tle, w aplikacji Finder: zmień nazwę pliku notatki.txt na plan.txt", "Finder"), ("W tle w Notatkach dopisz mleko", "Notatki"), ("W tle posprzątaj", nil),
    ("W tle przenieś tekst z Safari do Notatek", nil), ("W tle w Safari otwórz pocztę", "Safari"),
] as [(String, String?)])
func appOfARequest(text: String, app: String?) {
    let found = RealSession.appNamed(in: text, of: ["Finder", "Notatki", "Safari", "Google Chrome"])
    if app == nil, text.contains("przenieś") { #expect(found != "Finder") } else { #expect(found == app) }
}

@Suite struct FileSearchLibraryTests {
    @Test("Music's own library is left alone, the person's recordings are not", arguments: [("Music/Music", true), ("Music/iTunes", true), ("Movies/TV", true), ("Music/Nagrania", false), ("Documents/Music", false)])
    func library(path: String, isOne: Bool) {
        let home = URL(fileURLWithPath: "/Users/a")
        #expect(FileSearch.isLibrary(home.appendingPathComponent(path), home: home) == isOne)
    }
}
