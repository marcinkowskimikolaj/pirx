import Foundation
import Testing

@testable import PirxSession

@Suite struct WatchTests {
    private let began = Date(timeIntervalSince1970: 1000), before = Date(timeIntervalSince1970: 900), after = Date(timeIntervalSince1970: 1100)

    @Test("A download is done when its part is gone, or when a new file is there")
    func downloads() {
        var state = DownloadState(began: began)
        let old = (name: "stary.pdf", added: before)
        let done1 = state.isDone([old])
        #expect(!done1)
        let done2 = state.isDone([old, (name: "film.mp4.crdownload", added: after)])
        #expect(!done2)
        let done3 = state.isDone([old, (name: "film.mp4", added: before)])
        #expect(done3)
        // One so short that its part was never seen.
        var quick = DownloadState(began: began)
        let done4 = quick.isDone([old, (name: "faktura.pdf", added: after)])
        #expect(done4)
    }

    @Test("Another one still running is waited for")
    func several() {
        var state = DownloadState(began: began)
        let done5 = state.isDone([(name: "a.zip", added: after), (name: "b.zip.download", added: after)])
        #expect(!done5)
        let done6 = state.isDone([(name: "a.zip", added: after), (name: "b.zip", added: after)])
        #expect(done6)
    }
}

@Test("Silence is named after a while, and without a network sooner")
func silence() {
    #expect(Silence.after(seconds: 5, isOnline: false) == nil && Silence.after(seconds: 9, isOnline: false) == .offline)
    #expect(Silence.after(seconds: 12, isOnline: true) == nil && Silence.after(seconds: 25, isOnline: true) == .slow)
}
