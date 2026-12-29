import Testing
@testable import PirxCore

@Suite struct DatePartsTests {
    @Test("A date and a time are read from one form only, and a day that does not exist is none")
    func reading() {
        #expect(DateParts("2027-01-21")?.values == [.year: 2027, .month: 1, .day: 21])
        #expect(DateParts("9:05")?.values == [.hour: 9, .minute: 5])
        #expect(DateParts("2027-02-03T14:05")?.values == [.year: 2027, .month: 2, .day: 3, .hour: 14, .minute: 5])
        #expect(DateParts("2027-01")?.values == [.year: 2027, .month: 1])
        for wrong in ["", "21.01.2027", "2027-02-30", "2027-13-01", "25:00", "12:60", "2027-01-2109:30", "jutro"] { #expect(DateParts(wrong) == nil, "\(wrong)") }
    }

    @Test("The parts of a field are told by their numbers, in any order")
    func kinds() {
        #expect(DateParts.kinds(of: [1...31, 1...12, 1...275760]) == [.day, .month, .year])
        #expect(DateParts.kinds(of: [1...12, 1...31, 1...275760, 1...12, 0...59, 0...2]) == [.month, .day, .year, .hour, .minute, .halfOfDay])
        #expect(DateParts.kinds(of: [0...23, 0...59, 0...59]) == [.hour, .minute, .second])
        #expect(DateParts.kinds(of: [1...12, 1...275760]) == [.month, .year])
        #expect(["dzień", "miesiąc", "rok", "godzina", "minuty", "Year", "hours", "x"].map(DateParts.kind(named:)) == [.day, .month, .year, .hour, .minute, .year, .hour, nil])
    }

    @Test("Twelve hours have no zero")
    func twelveHours() {
        #expect(DateParts("00:15")?.number(for: .hour, twelve: true) == 12)
        #expect(DateParts("12:15")?.number(for: .hour, twelve: true) == 12)
        #expect(DateParts("14:15")?.number(for: .hour, twelve: true) == 2)
        #expect(DateParts("00:15")?.isAfternoon == false)
    }
}
