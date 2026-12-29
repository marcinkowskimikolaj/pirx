import Foundation
import Testing
@testable import PirxCore
@testable import PirxSession

@Suite struct GapsTests {
    @Test("What fills the gaps is read out of the sentence or after the name")
    func values() {
        let one = "Wystaw fakturę dla {klient}", two = "Przelej {kwota} zł do {komu}"
        #expect(Gaps.names(in: two) == ["kwota", "komu"])
        #expect(Gaps.values(of: "wystaw fakture dla Żółw i Syn.", in: one) == ["klient": "Żółw i Syn"])
        #expect(Gaps.values(of: "Przelej 120 zł do Anny", in: two) == ["kwota": "120", "komu": "Anny"])
        #expect(Gaps.values(of: "Wystaw paragon dla Nowak", in: one) == nil && Gaps.values(of: "Wystaw fakturę dla ", in: one) == nil)
        #expect(Gaps.values(of: one, in: one) == nil)
        #expect(Gaps.values(after: "Faktura", in: "faktura dla Nowak", for: one) == ["klient": "Nowak"])
        #expect(Gaps.values(after: "Faktura", in: "Faktura: Nowak, Syn i S-ka", for: one) == ["klient": "Nowak, Syn i S-ka"])
        #expect(Gaps.values(after: "Przelew", in: "przelew 120, Anna", for: two) == ["kwota": "120", "komu": "Anna"])
        #expect(Gaps.values(after: "Faktura", in: "Faktura", for: one) == [:])
        #expect(Gaps.values(after: "Faktura", in: "Fakturownia Nowak", for: one) == nil)
        #expect(Gaps.fill(two, with: ["kwota": "{komu}", "komu": "Jan"]) == "Przelej {komu} zł do Jan")
    }

    private func step(_ tool: AgentCall.Tool, label: String? = nil, _ change: (inout AgentCall) -> Void) -> Recipe.Step {
        var call = AgentCall(tool: tool, client: "")
        change(&call)
        return .init(call: call, role: label == nil ? nil : "AXTextField", label: label)
    }

    @Test("The way for one client is the way for the next, in every place his name stands")
    func generalised() throws {
        let form = SavedForm(template: "Faktura dla {klient}, plik {plik}", values: ["klient": "Jan Nowak", "plik": "umowa.pdf"])
        let recipe = Recipe(request: form.template, start: nil, steps: [
            step(.open) { $0.url = "https://example.com/?q=Jan%20Nowak&x=1" }, step(.type, label: "Klient") { $0.text = "Jan Nowak" },
            step(.click, label: "Wybierz: Jan Nowak") { _ in }, step(.chooseFile) { $0.file = "/Users/a/Documents/umowa.pdf" }, step(.type, label: "Uwagi") { $0.text = "Jan Nowakowski" },
        ])
        let opened = try #require(recipe.opened(for: form))
        #expect(opened.steps[1].call.text == "{klient}" && opened.steps[2].label == "Wybierz: {klient}" && opened.steps[4].call.text == "Jan Nowakowski")
        let next = opened.filled(with: ["klient": "Żak & Co", "plik": "aneks.pdf"])
        #expect(next.steps[0].call.url == "https://example.com/?q=%C5%BBak%20%26%20Co&x=1")
        #expect(next.steps[1].call.text == "Żak & Co" && next.steps[3].call.file == "/Users/a/Documents/aneks.pdf")
    }

    @Test("A way in which the value stands nowhere, or in a script, is not kept")
    func refused() {
        let form = SavedForm(template: "Faktura dla {klient}", values: ["klient": "Nowak"])
        #expect(Recipe(request: "", start: nil, steps: [step(.type, label: "Klient") { $0.text = "Kowalski" }]).opened(for: form) == nil)
        #expect(Recipe(request: "", start: nil, steps: [step(.type, label: "Klient") { $0.text = "Nowak" }, step(.script) { $0.code = "say \"Nowak\"" }]).opened(for: form) == nil)
        // "1" in two places: which of them is the amount?
        let count = SavedForm(template: "Zamów {ile} sztuk", values: ["ile": "1"])
        #expect(Recipe(request: "", start: nil, steps: [step(.type, label: "Ilość") { $0.text = "1" }, step(.type, label: "Rabat") { $0.text = "1%" }]).opened(for: count) == nil)
        #expect(Recipe(request: "", start: nil, steps: [step(.type, label: "Ilość") { $0.text = "1" }]).opened(for: count) != nil)
        // Only a file whose name is the gap may be looked for elsewhere; in the folder of a client it may not.
        func file(_ path: String) -> Bool? { Recipe(request: "", start: nil, steps: [step(.chooseFile) { $0.file = path }]).filled(with: ["plik": "a.pdf", "klient": "Nowak"]).steps[0].mayMove }
        #expect(file("/D/{plik}") == true && file("/D/{klient}/umowa.pdf") == false && file("/D/{klient}/{plik}") == false)
        #expect(AXActions.isRemnant("complains if a part an 18", of: "complains if a part hung. It left an 18") && AXActions.isRemnant("\n\n", of: "abc") && !AXActions.isRemnant("Inne pole", of: "Tekst do wpisania"))
        #expect(Recipe(request: "", start: nil, steps: [step(.press) { $0.keys = "cmd+s" }]).opened(for: SavedForm(template: "Zapisz"))?.count == 1)
    }

    @Test("The way of a session says which app comes when")
    func apps() {
        func at(_ app: String) -> Recipe.Step { .init(call: AgentCall(tool: .press, client: ""), app: app) }
        let steps = RealSession.withApps([at("com.apple.finder"), at("com.apple.finder"), at("com.apple.TextEdit")])
        #expect(steps.map(\.call.tool) == [.open, .press, .press, .open, .press])
        #expect(steps[3].call.app?.isEmpty == false)
        var open = AgentCall(tool: .open, client: "")
        open.url = "https://example.com"
        #expect(RealSession.withApps([.init(call: open), at("com.apple.Safari")]).map(\.call.tool) == [.open, .press])
    }
}

@Suite struct UseTests {
    @Test("What a request took is kept as one line, and only an account with nothing left is a case for another model")
    func use() {
        let use = BrainUse(tokens: 18_200, cached: 12_000) + BrainUse(tokens: 800)
        #expect(BrainUse(line: use.line) == use && use.tokens == 19_000 && BrainUse(line: "x") == nil)
        if case .ranOut = ClaudeBrain.failure("You've hit your usage limit") {} else { Issue.record("a limit is no plain failure") }
        if case .failed = ClaudeBrain.failure("Please run /login") {} else { Issue.record("a login is no limit") }
    }

    @Test("After so many steps it is time to ask, and a yes is good for as many again")
    func steps() {
        let turn = ClaudeTurn()
        #expect((0..<3).allSatisfy { _ in turn.countStep(limit: 3) == nil } && turn.countStep(limit: 3) == 3)
        turn.grantMore()
        #expect(turn.countStep(limit: 3) == nil && turn.countStep(limit: 3) == nil && turn.countStep(limit: 3) == 6 && turn.countStep(limit: 0) == nil)
    }
}
