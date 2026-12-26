import Foundation
import PirxCore

/// Kiedy zapisane polecenie rusza samo.
struct Schedule: Codable, Equatable {
    enum Days: String, Codable, CaseIterable { case once, daily, workdays }
    var days: Days
    /// Minuta dnia; przy `once` nieużywana.
    var minute: Int
    /// Przy `once`: dokładna chwila.
    var date: Date?
    /// Ostatnie uruchomienie albo chwila zapisania: wcześniejsze pory już się nie liczą.
    var after: Date

    /// Spóźnione o tyle jeszcze rusza (Mac spał), bardziej już nie.
    static let grace: TimeInterval = 2 * 3600

    /// Pora, która minęła, a polecenie jeszcze nie ruszyło; nil, gdy żadna nie czeka.
    private func missed(_ now: Date, _ calendar: Calendar) -> Date? {
        if days == .once { return date.flatMap { $0 > after && $0 <= now ? $0 : nil } }
        // Wczorajsza też: Mac mógł się obudzić po północy.
        for day in [0, -1] {
            guard let there = calendar.date(byAdding: .day, value: day, to: now), !(days == .workdays && calendar.isDateInWeekend(there)),
                let time = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: there)
            else { continue }
            if time > after, time <= now { return time }
        }
        return nil
    }

    func isDue(_ now: Date, _ calendar: Calendar = .current) -> Bool {
        missed(now, calendar).map { now.timeIntervalSince($0) < Self.grace } ?? false
    }

    /// Jednorazowe, na które jest już za późno.
    func isLost(_ now: Date, _ calendar: Calendar = .current) -> Bool { days == .once && missed(now, calendar) != nil && !isDue(now, calendar) }

    var clock: String { String(format: "%d:%02d", minute / 60, minute % 60) }

    func words(_ now: Date = Date(), _ calendar: Calendar = .current) -> String {
        switch days {
        case .daily: return L("codziennie o \(clock)")
        case .workdays: return L("w dni robocze o \(clock)")
        case .once:
            guard let date else { return "" }
            let time = date.formatted(.dateTime.hour().minute().locale(AppLanguage.current.locale))
            let day = calendar.isDate(date, inSameDayAs: now) ? L("dziś") : date < now ? L("wczoraj") : L("jutro")
            return L("\(day) o \(time)")
        }
    }

    /// „8”, „8:30”, „17.05” jako minuta dnia.
    static func minute(_ text: String) -> Int? {
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: /(\d{1,2})(?:[:.](\d{2}))?/), let hour = Int(match.output.1), hour < 24 else { return nil }
        let minutes = match.output.2.flatMap { Int($0) } ?? 0
        return minutes < 60 ? hour * 60 + minutes : nil
    }

    /// „8” i „wieczorem” to 20:00.
    static func minute(_ text: String, _ part: String?) -> Int? {
        guard let minute = minute(text) else { return nil }
        switch part?.lowercased() {
        case "wieczorem", "po południu", "pm", "in the evening", "in the afternoon", "at night": return minute < 12 * 60 ? minute + 12 * 60 : minute
        case "am" where minute >= 12 * 60 && minute < 13 * 60: return minute - 12 * 60
        case "w nocy": return minute >= 12 * 60 && minute < 13 * 60 ? minute - 12 * 60 : (8 * 60..<12 * 60).contains(minute) ? minute + 12 * 60 : minute
        default: return minute
        }
    }

    /// „Jutro o 9 spotkanie z Anną, wpisz do kalendarza” mówi, kiedy jest spotkanie, a nie kiedy Pirx ma ruszyć.
    private static func isAppointment(_ rest: Substring) -> Bool {
        let said = foldedWords(String(rest)), first = said.first ?? ""
        return ["spotkani", "wizyt", "rozmow", "lekarz", "dentyst", "termin", "mam", "jest", "bedzie", "urodzin", "obiad", "kolacj", "lot", "pociag"].contains { first.hasPrefix($0) }
    }

    /// „Codziennie o 8 streść pocztę”, „za 10 minut przypomnij mi o herbacie”: pora i samo polecenie.
    static func parse(_ text: String, now: Date = Date(), _ calendar: Calendar = .current) -> (when: Schedule, request: String)? {
        func rest(_ text: Substring) -> String? {
            let rest = text.trimmingCharacters(in: CharacterSet(charactersIn: " ,:"))
            // Samo „o 8 rano” nie jest poleceniem.
            return foldedWords(rest).count > 1 ? rest.prefix(1).uppercased() + rest.dropFirst() : nil
        }
        if let match = text.wholeMatch(of: /(codziennie|w dni robocze)\s+o\s+(?:godzinie\s+)?(\d{1,2}(?:[:.]\d{2})?)(?:\s+(rano|wieczorem|po południu|w nocy|w południe))?[\s,:]+(.+)/.ignoresCase().dotMatchesNewlines()),
            let minute = minute(String(match.output.2), match.output.3.map(String.init)), let request = rest(match.output.4) {
            return (Schedule(days: match.output.1.lowercased() == "codziennie" ? .daily : .workdays, minute: minute, after: now), request)
        }
        if let match = text.wholeMatch(of: /za\s+(?:(\d{1,3})\s+)?(minut\w*|godzin\w*)[\s,:]+(.+)/.ignoresCase().dotMatchesNewlines()), let request = rest(match.output.3) {
            let count = match.output.1.flatMap { Int($0) } ?? 1
            let seconds = Double(count) * (match.output.2.lowercased().hasPrefix("m") ? 60 : 3600)
            guard count > 0, seconds <= 24 * 3600 else { return nil }
            return (Schedule(days: .once, minute: 0, date: now.addingTimeInterval(seconds), after: now), request)
        }
        if let match = text.wholeMatch(of: /(jutro\s+)?o\s+(?:godzinie\s+)?(\d{1,2}(?:[:.]\d{2})?)(?:\s+(rano|wieczorem|po południu|w nocy|w południe))?[\s,:]+(.+)/.ignoresCase().dotMatchesNewlines()),
            !isAppointment(match.output.4), let minute = minute(String(match.output.2), match.output.3.map(String.init)), let request = rest(match.output.4),
            let today = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now),
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) {
            // Pora, która dziś minęła, to jutrzejsza.
            return (Schedule(days: .once, minute: 0, date: match.output.1 != nil || today <= now ? tomorrow : today, after: now), request)
        }
        return parseEnglish(text, now: now, calendar, rest: rest)
    }

    /// The same said in English: "every day at 8 summarise my mail", "in 10 minutes remind me about the tea", "tomorrow at 5pm …".
    private static func parseEnglish(_ text: String, now: Date, _ calendar: Calendar, rest: (Substring) -> String?) -> (when: Schedule, request: String)? {
        if let match = text.wholeMatch(of: /(every day|daily|on workdays|on weekdays|every weekday)\s+at\s+(\d{1,2}(?:[:.]\d{2})?)\s*(am|pm|in the evening|in the afternoon|at night|in the morning)?[\s,:]+(.+)/.ignoresCase().dotMatchesNewlines()),
            let minute = minute(String(match.output.2), match.output.3.map(String.init)), let request = rest(match.output.4) {
            return (Schedule(days: ["every day", "daily"].contains(match.output.1.lowercased()) ? .daily : .workdays, minute: minute, after: now), request)
        }
        if let match = text.wholeMatch(of: /in\s+(\d{1,3}|an?)\s+(minutes?|hours?)[\s,:]+(.+)/.ignoresCase().dotMatchesNewlines()), let request = rest(match.output.3) {
            let seconds = Double(Int(match.output.1) ?? 1) * (match.output.2.lowercased().hasPrefix("m") ? 60 : 3600)
            guard seconds > 0, seconds <= 24 * 3600 else { return nil }
            return (Schedule(days: .once, minute: 0, date: now.addingTimeInterval(seconds), after: now), request)
        }
        if let match = text.wholeMatch(of: /(tomorrow\s+)?at\s+(\d{1,2}(?:[:.]\d{2})?)\s*(am|pm|in the evening|in the afternoon|at night|in the morning)?[\s,:]+(.+)/.ignoresCase().dotMatchesNewlines()),
            !["meeting", "appointment", "call", "there", "i", "lunch", "dinner", "flight", "train"].contains(match.output.4.split(separator: " ").first?.lowercased() ?? ""),
            let minute = minute(String(match.output.2), match.output.3.map(String.init)), let request = rest(match.output.4),
            let today = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now), let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) {
            return (Schedule(days: .once, minute: 0, date: match.output.1 != nil || today <= now ? tomorrow : today, after: now), request)
        }
        return nil
    }
}

/// „Zapisz to jako Raport”: nazwa dla poprzedniego polecenia.
func nameToSave(_ text: String) -> String? {
    (text.wholeMatch(of: /(?:zapisz|zapamiętaj)\s+(?:to|to polecenie|ostatnie polecenie)\s+jako\s+(.{1,60}?)[.!]?/.ignoresCase())
        ?? text.wholeMatch(of: /(?:save|remember)\s+(?:this|that|it)\s+as\s+(.{1,60}?)[.!]?/.ignoresCase()))
        .map { $0.output.1.trimmingCharacters(in: CharacterSet(charactersIn: " „”\"")) }.flatMap { $0.isEmpty ? nil : $0 }
}
