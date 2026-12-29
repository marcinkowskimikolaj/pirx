import Foundation

// ---------------------------------------------------------------------------
// DateParts — a date or a time for a field that has a part for each number
//
// A page shows them in the order of the person's language. What each part is
// for shows in the numbers it takes, which are the same in every language.
// ---------------------------------------------------------------------------

public struct DateParts: Equatable, Sendable {
    public enum Part: Sendable { case year, month, day, hour, minute, second, halfOfDay }
    public private(set) var values: [Part: Int] = [:]

    public static let formats = "2027-01-21, 09:30 or 2027-01-21 09:30"

    /// "2027-01-21", "2027-01", "09:30", "09:30:15" or a date and a time. nil for anything else, also for a day that does not exist:
    /// 03.04 is another day in another country, so it is not guessed.
    public init?(_ text: String) {
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: /(?:(\d{4})-(\d{1,2})(?:-(\d{1,2}))?)?(?:(?:^|[T ]+)(\d{1,2}):(\d{2})(?::(\d{2}))?)?/) else { return nil }
        let found: [(Part, Substring?)] = [(.year, match.1), (.month, match.2), (.day, match.3), (.hour, match.4), (.minute, match.5), (.second, match.6)]
        for (part, digits) in found { values[part] = digits.flatMap { Int($0) } }
        guard !values.isEmpty, 0...23 ~= values[.hour] ?? 0, 0...59 ~= values[.minute] ?? 0, 0...59 ~= values[.second] ?? 0, 1...12 ~= values[.month] ?? 1 else { return nil }
        if let day = values[.day] {
            guard let month = Calendar(identifier: .gregorian).date(from: DateComponents(year: values[.year], month: values[.month])),
                Calendar(identifier: .gregorian).range(of: .day, in: .month, for: month)?.contains(day) == true else { return nil }
        }
    }

    /// What the parts of a field are for, by the least and the most each takes. nil for one that cannot be told.
    public static func kinds(of ranges: [ClosedRange<Int>]) -> [Part?] {
        var kinds: [Part?] = ranges.map { range in
            switch range.upperBound {
            case 1000...: .year
            case 28...31: .day
            case 59: .minute
            case 23, 24, 11: .hour
            default: nil
            }
        }
        // The seconds come after the minutes.
        if let first = kinds.firstIndex(of: .minute), let last = kinds.lastIndex(of: .minute), first != last { kinds[last] = .second }
        // Twelve hours and twelve months look the same: the hour stands right before the minutes.
        for index in ranges.indices where kinds[index] == nil {
            if ranges[index].upperBound == 12 {
                kinds[index] = kinds.indices.contains(index + 1) && kinds[index + 1] == .minute ? .hour : .month
            } else if ranges[index].upperBound <= 2, kinds[..<index].contains(.minute) { kinds[index] = .halfOfDay }
        }
        return kinds
    }

    /// Safari gives its parts no limits, only names in its own language. The beginning is enough: "minuty", "minutes".
    public static func kind(named name: String) -> Part? {
        let name = name.lowercased().folding(options: .diacriticInsensitive, locale: nil)
        let names: [(Part, [String])] = [
            (.day, ["dzien", "day", "tag", "jour", "dia", "giorno", "dag"]), (.month, ["miesiac", "month", "monat", "mois", "mes", "maand"]),
            (.year, ["rok", "year", "jahr", "annee", "ano", "anno", "jaar"]), (.minute, ["minut"]), (.second, ["sekund", "second", "segundo"]),
            (.hour, ["godzin", "hour", "stunde", "heure", "hora", "ora", "uur"]), (.halfOfDay, ["am/pm", "am", "pm", "przed", "a. m."]),
        ]
        return names.first { $0.1.contains { name.hasPrefix($0) } }?.0
    }

    /// The number for a part; `twelve`: the hours go to 12, with a half of the day after them.
    public func number(for part: Part, twelve: Bool = false) -> Int? {
        switch part {
        case .hour where twelve: values[.hour].map { ($0 + 11) % 12 + 1 }
        case .second: values[.second] ?? values[.minute].map { _ in 0 }
        default: values[part]
        }
    }
    public var isAfternoon: Bool { (values[.hour] ?? 0) >= 12 }

    /// What is not said stays as it is in `now`.
    public func date(basedOn now: Date) -> Date? {
        var parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        if let year = values[.year] { (parts.year, parts.month, parts.day) = (year, values[.month], values[.day] ?? 1) }
        if let hour = values[.hour] { (parts.hour, parts.minute, parts.second) = (hour, values[.minute], values[.second] ?? 0) }
        return Calendar.current.date(from: parts)
    }
}
