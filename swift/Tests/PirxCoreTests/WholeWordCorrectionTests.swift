import Testing
@testable import PirxCore

@Suite struct WholeWordCorrectionTests {
    @Test("A correction changes whole words only", arguments: [
        ("Say no now, no.", ["no": "Notes"], "Say Notes now, Notes."),
        ("open Get Hub's page", ["get hub": "GitHub"], "open GitHub's page"),
        ("open get hubs", ["get hub": "GitHub"], "open get hubs"),
        ("forget hub", ["get hub": "GitHub"], "forget hub"),
        ("nono no", ["no": "no no"], "nono no no"),
        ("play café", ["caf": "x"], "play café"),
        ("open c++ docs", ["c++": "Swift"], "open Swift docs"),
        ("깃헙을 열어", ["깃헙": "GitHub"], "GitHub을 열어"),
        ("type no", ["no": "Notes"], "type no"),
    ])
    func wholeWords(text: String, words: [String: String], expected: String) {
        #expect(CustomWords.apply(text, user: words) == expected)
    }

    @Test("Nothing is changed that the person did not ask for, such as an address")
    func onlyTheirs() {
        #expect(CustomWords.apply("go to archive.org", user: [:]) == "go to archive.org")
        #expect(CustomWords.apply("otwórz Klod i pobierz listę", user: CustomWords.parse("klod = Claude\n# uwaga\nzły wiersz")) == "otwórz Claude i pobierz listę")
    }
}
