import CoreGraphics
import Testing
@testable import PirxCore
@testable import PirxSession

@Suite struct PageInputTests {
    @Test func theWayEndsOnTheControlAndGoesThroughPlacesBetween() {
        let way = PageInput.way(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 610, y: 310), bend: 0.1)
        #expect(way.last?.point == CGPoint(x: 610, y: 310))
        #expect(way.count >= 4 && way.map(\.afterMs).reduce(0, +) < 300)
        // Slow at both ends.
        func length(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }
        #expect(length(way[0].point, CGPoint(x: 10, y: 10)) < length(way[way.count / 2].point, way[way.count / 2 - 1].point))
        #expect(PageInput.way(from: .zero, to: CGPoint(x: 1, y: 1)).count == 1)
    }

    @Test func theClickStaysOnASmallControl() {
        let frame = CGRect(x: 100, y: 100, width: 14, height: 10)
        for _ in 0..<200 { #expect(frame.contains(PageInput.place(on: frame))) }
    }

    @Test(arguments: [1, 12, 60, 300]) func typingNeverTakesLong(count: Int) {
        let beats = PageInput.rhythm(String(repeating: "a", count: count))
        #expect(beats.count == count)
        #expect(beats.map { $0.holdMs + $0.pauseMs }.reduce(0, +) < 4500)
    }

    @Test func aBurstOfPagesOfOneSiteIsSpreadOut() {
        let pace = SitePace()
        for _ in 0..<SitePace.most { #expect(pace.delayMs(for: "a.pl", now: 1000) == 0) }
        #expect(pace.delayMs(for: "a.pl", now: 2000) == SitePace.withinMs - 1000)
        #expect(pace.delayMs(for: "b.pl", now: 2000) == 0)
        #expect(pace.delayMs(for: "a.pl", now: 70_000) == 0)
    }

    @Test(arguments: [
        ("App: Safari\n- [e4] check box “Nie jestem robotem”", PageChallenge.personTest),
        ("Window: Just a moment...\nVerify you are human", .personTest),
        ("- [e9] group “Widget containing a Cloudflare security challenge”", .personTest),
        ("429 Too Many Requests\nnginx", .tooMany),
        ("# How to add a captcha to your site\nThe words verify you are human appear when the service thinks a visitor may be a robot, and there is more to it.", nil),
        ("- [e2] button “Zapisz zmiany”", nil),
        ("- [e2] link “reCAPTCHA”\nWindow: Kontakt", nil),
        ("- [e2] check box “I am human”", .personTest),
        ("Done: click Poczta.\nNew in the window:\nToo many requests, ticket 12", nil),
    ] as [(String, PageChallenge?)]) func aTestForAPersonIsRecognized(text: String, found: PageChallenge?) {
        #expect(PageChallenge.found(in: text) == found)
    }

    @Test("Letters are used only when the first one leads straight to the option", arguments: [("Polski", "Dansk", true), ("Polski", "Deutsch", false), ("Dansk", "Deutsch", true), ("English", "Dansk", true), ("Polski", "Suomi", false), ("Nieznany", "Dansk", false)])
    func letters(current: String, option: String, isStraight: Bool) {
        #expect(PageInput.leadsStraight(to: option, from: current, in: ["Polski", "Dansk", "Deutsch", "English"]) == isStraight)
    }

    @Test func onlyTheBoxItselfIsLeftToThePerson() {
        #expect(PageChallenge.isTest("I'm not a robot"))
        #expect(PageChallenge.isTest("Potwierdź, że jesteś człowiekiem"))
        #expect(PageChallenge.isTest("I am human"))
        #expect(!PageChallenge.isTest("Robot sprzątający, 899 zł"))
    }
}
