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
    // What only the browser says is no answer of the page.
    let bar = agentListing(app: "Safari", window: "Sklep", reading: reading, find: "Zakładka")
    #expect(bar.contains("Nothing in this page says") && bar.contains("In the browser around the page:"))
    let both = agentListing(app: "Safari", window: "Sklep", reading: reading, find: "120 | Adres | rower")
    #expect(both.contains("120 zł") && both.contains("Not in the text of this page: \u{201C}Adres\u{201D}, \u{201C}rower\u{201D}.") && both.contains("Adres\u{201D}\n") == false && both.hasSuffix("text field \u{201C}Adres\u{201D}"))
}

@Suite struct LinkTargetTests {
    @Test(arguments: [
        ("https://a.pl/edytuj?id=7", "/edytuj?id=7"), ("https://a.pl/", nil), ("https://a.pl/wypisz?token=0123456789012345678901234567890123456789012345678901234567890", nil),
    ] as [(String, String?)])
    func onlyAShortAddressIsTold(address: String, told: String?) { #expect(shortTarget(address) == told) }
}
