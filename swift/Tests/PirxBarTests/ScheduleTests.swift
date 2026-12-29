import Foundation
import Testing
@testable import PirxBar

@Suite struct ScheduleTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return calendar
    }()
    /// 2026-12-25 to piątek.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test("Pora i polecenie z jednego zdania")
    func parsing() throws {
        let now = at(25, 12)
        func parse(_ text: String) -> (when: Schedule, request: String)? { Schedule.parse(text, now: now, calendar) }
        let daily = try #require(parse("Codziennie o 8:30 streść moją pocztę"))
        #expect(daily.when.days == .daily && daily.when.minute == 510 && daily.request == "Streść moją pocztę")
        #expect(try #require(parse("w dni robocze o 9 rano, otwórz kalendarz")).when.days == .workdays)
        #expect(try #require(parse("Za 10 minut przypomnij mi o herbacie")).when.date == now.addingTimeInterval(600))
        #expect(try #require(parse("za godzinę zapisz dokument")).when.date == now.addingTimeInterval(3600))
        #expect(try #require(parse("o 17:30 otwórz kalendarz")).when.date == at(25, 17, 30))
        // Pora, która dziś minęła, to jutrzejsza.
        #expect(try #require(parse("o 8 otwórz kalendarz")).when.date == at(26, 8))
    }

    @Test("To samo po angielsku")
    func english() throws {
        let now = at(25, 12)
        func parse(_ text: String) -> (when: Schedule, request: String)? { Schedule.parse(text, now: now, calendar) }
        let daily = try #require(parse("Every day at 8:30 summarise my mail"))
        #expect(daily.when.days == .daily && daily.when.minute == 510 && daily.request == "Summarise my mail")
        #expect(try #require(parse("on workdays at 9 am, open the calendar")).when.days == .workdays)
        #expect(try #require(parse("in 10 minutes remind me about the tea")).when.date == now.addingTimeInterval(600))
        #expect(try #require(parse("in an hour save the document")).when.date == now.addingTimeInterval(3600))
        #expect(try #require(parse("at 5:30 pm open the calendar")).when.date == at(25, 17, 30))
        #expect(try #require(parse("tomorrow at 12 am lock the screen")).when.date == at(26, 0))
        #expect(parse("tomorrow at 9 meeting with Anna, put it in the calendar") == nil)
        #expect(nameToSave("save this as Report") == "Report")
        #expect(Everyday.parse("please mute") == .mute(true) && Everyday.parse("set the volume to 40%") == .volumeTo(40))
        #expect(Everyday.parse("remember that I like short answers") == .remember("I like short answers"))
        #expect(Everyday.reminder("remind me about the tea") == .remind("the tea"))
    }

    @Test("Co tydzień i co godzinę, po polsku i po angielsku")
    func repeating() throws {
        let now = at(25, 12)
        func parse(_ text: String) -> (when: Schedule, request: String)? { Schedule.parse(text, now: now, calendar) }
        for text in ["W każdy poniedziałek o 9 streść pocztę", "co poniedziałek o 9 streść pocztę", "w poniedziałki o 9: streść pocztę", "Every Monday at 9 streść pocztę", "on Mondays at 9 am streść pocztę"] {
            let found = try #require(parse(text), "\(text)")
            #expect(found.when.days == .weekly && found.when.weekdays == [2] && found.when.minute == 540 && found.request == "Streść pocztę", "\(text)")
        }
        #expect(try #require(parse("w środy i piątki o 17:30 zapisz raport")).when.weekdays == [4, 6])
        #expect(try #require(parse("every tuesday and thursday at 5 pm save the report")).when.weekdays == [3, 5])
        for (text, minutes) in [("Co godzinę sprawdź pocztę", 60), ("co 2 godziny sprawdź pocztę", 120), ("co 30 minut sprawdź pocztę", 30), ("Every hour check my mail", 60), ("every 45 minutes check my mail", 45)] {
            let found = try #require(parse(text), "\(text)")
            #expect(found.when.days == .hourly && found.when.every == minutes, "\(text)")
        }
        // Najbliższy poniedziałek to nie każdy, a co minutę to za często.
        for text in ["W poniedziałek o 9 streść pocztę", "co minutę sprawdź pocztę", "Co godzinę temu pisał Marek", "w domu o 9 sprawdź pocztę", "every time at 9 check my mail", "Co środa o 9"] { #expect(parse(text) == nil, "\(text)") }
    }

    @Test("Co tydzień rusza tylko w swój dzień, a co godzinę po uśpieniu raz")
    func repeatingDue() {
        var weekly = Schedule(days: .weekly, minute: 540, after: at(25, 12), weekdays: [2])
        // 28 grudnia 2026 to poniedziałek.
        #expect(!weekly.isDue(at(27, 9), calendar) && weekly.isDue(at(28, 9), calendar) && weekly.isDue(at(28, 10, 30), calendar) && !weekly.isDue(at(29, 9), calendar))
        weekly.after = at(28, 9)
        #expect(!weekly.isDue(at(28, 9, 1), calendar))
        #expect(weekly.words(at(25, 12), calendar) == "w każdy poniedziałek o 9:00")
        var hourly = Schedule(days: .hourly, minute: 0, after: at(25, 12), every: 60)
        #expect(!hourly.isDue(at(25, 12, 59), calendar) && hourly.isDue(at(25, 13), calendar) && hourly.isDue(at(25, 19, 20), calendar))
        hourly.after = at(25, 19, 20)
        #expect(!hourly.isDue(at(25, 19, 21), calendar) && hourly.isDue(at(25, 20, 20), calendar))
        // Zapisane przez starszą wersję czyta się dalej.
        #expect((try? JSONDecoder().decode(Schedule.self, from: Data(#"{"days":"daily","minute":480,"after":0}"#.utf8)))?.days == .daily)
    }

    @Test("Pora dnia liczy się tak, jak ją mówimy", arguments: [
        ("Codziennie o 8 wieczorem streść pocztę", 1200), ("w dni robocze o 3:30 po południu otwórz kalendarz", 930), ("codziennie o 11 w nocy zapisz dokument", 1380),
        ("codziennie o 20 wieczorem streść pocztę", 1200), ("codziennie o 8 rano streść pocztę", 480),
    ])
    func partsOfDay(text: String, minute: Int) throws {
        let parsed = try #require(Schedule.parse(text, now: at(25, 12), calendar))
        #expect(parsed.when.minute == minute)
        #expect(!parsed.request.contains("ieczorem") && !parsed.request.contains("południu"))
    }

    @Test("Wczorajsza pora rusza po północy, a zgubiona jednorazowa daje znać")
    func overnight() {
        let late = Schedule(days: .daily, minute: 23 * 60 + 30, after: at(25, 12))
        #expect(late.isDue(at(26, 0, 40), calendar) && !late.isDue(at(26, 2), calendar))
        let once = Schedule(days: .once, minute: 0, date: at(25, 13), after: at(25, 12))
        #expect(!once.isLost(at(25, 12, 30), calendar) && !once.isLost(at(25, 14), calendar) && once.isLost(at(25, 16), calendar))
        #expect(once.words(at(26, 9), calendar).hasPrefix("wczoraj"))
    }

    @Test("Zwykłe polecenia zostają zwykłe", arguments: [
        "O co chodzi w tym mailu?", "Codziennie o tym myślę", "Dodaj spotkanie jutro o 10", "O 8 rano", "za 5 minut", "Codziennie o 25 streść pocztę", "Zadzwoń za 10 minut do Anny", "Jutro o 9 spotkanie z Anną, wpisz do kalendarza", "O 17 mam dentystę, dodaj",
    ])
    func others(text: String) { #expect(Schedule.parse(text, now: at(25, 12), calendar) == nil) }

    @Test("Rusza raz o swojej porze, także gdy Mac spał, ale nie po dwóch godzinach")
    func due() {
        var daily = Schedule(days: .daily, minute: 480, after: at(25, 9))
        #expect(!daily.isDue(at(25, 9, 1), calendar))
        #expect(!daily.isDue(at(26, 7, 59), calendar) && daily.isDue(at(26, 8), calendar) && daily.isDue(at(26, 9, 30), calendar) && !daily.isDue(at(26, 10, 1), calendar))
        daily.after = at(26, 8)
        #expect(!daily.isDue(at(26, 8, 1), calendar) && daily.isDue(at(27, 8), calendar))
        let workdays = Schedule(days: .workdays, minute: 480, after: at(25, 9))
        #expect(!workdays.isDue(at(26, 8), calendar) && workdays.isDue(at(28, 8), calendar))
    }

    @Test("Nazwa dla poprzedniego polecenia")
    func names() {
        #expect(nameToSave("Zapisz to jako Raport.") == "Raport" && nameToSave("zapamiętaj to polecenie jako „Poranna poczta”") == "Poranna poczta")
        #expect(nameToSave("Zapisz to jako") == nil && nameToSave("Zapisz plik") == nil)
    }
}
