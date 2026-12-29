import Foundation
import Testing
@testable import PirxCore

@Test("Long runs of filters are cut to the first ones, rows of a list and short runs are not")
func shorterRuns() {
    let filters = (1...30).flatMap { ["- [e\($0)] check box \u{201C}Filtr \($0)\u{201D} (off)", "\($0 * 7)"] }
    let page = ["# Wyniki"] + filters + ["- [e90] link \u{201C}Hotel\u{201D}", "350 zł"]
    let short = shorter(page)
    #expect(short.count == 1 + 15 + 1 + 1 + 2 && short.contains("[22 more of these: check box. Look with `find` for one of them.]") && short.suffix(2) == page.suffix(2))
    let rows = (1...30).flatMap { [ROW_LINE, "- [e\($0)] button \u{201C}Usuń\u{201D}"] }
    #expect(shorter(rows) == rows && shorter(Array(filters.prefix(20))) == Array(filters.prefix(20)))
}

@Test("Unbreakable blanks are found by plain ones")
func blanks() {
    #expect(plainBlanks("Wybrano\u{A0}14") == "Wybrano 14" && lines(["Biurko i\u{A0}Dock"], about: "Biurko i Dock").count == 1)
}

@Test("Around a page only the address is kept, and rows stay rows")
func pageOnly() {
    func control(_ role: String, _ label: String) -> WindowItem { .control(Element(id: "", role: role, label: label, x: 0, y: 0, width: 9, height: 9, enabled: true)) }
    var reading = WindowReading(items: [control("AXButton", "Wstecz"), control("AXTextField", "Adres"), control("AXButton", "Zakładka"), control("AXButton", "Kup"), .text("120 zł")], rowStarts: [3])
    #expect(reading.pageOnly().items.count == 5)
    reading.aroundPage = [0, 1, 2]
    let page = reading.pageOnly()
    #expect(page.items.count == 3 && page.rowStarts == [1])
    let listing = agentListing(app: "Safari", window: "Sklep", reading: reading)
    #expect(!listing.contains("Wstecz") && listing.contains("Adres") && listing.contains("Kup") && listing.contains("Content ("))
    #expect(agentListing(app: "Safari", window: "Sklep", reading: reading, find: "Zakładka").contains("Zakładka\u{201D}"))
}

@Test("The same buttons under every comment are listed for the first ones only")
func repeatedButtons() {
    let page = (0..<30).flatMap { ["Comment number \($0)", "- [a\($0)] check box \u{201C}Upvote\u{201D} (off)", "- [b\($0)] button \u{201C}Reply\u{201D}"] } + ["- [x] button \u{201C}Send\u{201D}"]
    let short = withoutRepeats(page)
    #expect(short.filter { $0.contains("button \u{201C}Reply\u{201D}") }.count == 6 && short.contains("Comment number 29") && short.contains("- [x] button \u{201C}Send\u{201D}"))
    #expect(short.last?.contains("\u{201C}Reply\u{201D} 24\u{D7}") == true)
    #expect(withoutRepeats(Array(page.prefix(27))) == Array(page.prefix(27)))
}
