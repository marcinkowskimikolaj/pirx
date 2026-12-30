import Testing
@testable import PirxSession

@Suite struct PlanFirstTests {
    @Test(arguments: [
        ("Najpierw pokaż: posprzątaj skrzynkę", "posprzątaj skrzynkę"), ("najpierw pokaż, co zrobisz: posprzątaj skrzynkę", "posprzątaj skrzynkę"), ("Zaplanuj: przenieś pliki", "przenieś pliki"),
        ("First show me what you would do: tidy my inbox", "tidy my inbox"), ("Plan first: tidy my inbox", "tidy my inbox"),
        ("Pokaż mi, jak dodać podpis", nil), ("Zaplanuj spotkanie z Anną", nil), ("Najpierw otwórz Mail", nil),
    ] as [(String, String?)])
    func task(said: String, task: String?) { #expect(PlanFirst.task(in: said) == task) }

    @Test func nothingButLookingIsAllowed() {
        for tool in [AgentCall.Tool.click, .type, .press, .set, .open, .script, .steps, .drag, .chooseFile, .signIn, .scroll] { #expect(!PlanFirst.allowed.contains(tool)) }
        #expect(PlanFirst.isGo("Zrób to!") && PlanFirst.isGo("tak") && !PlanFirst.isGo("nie"))
    }
}
