import Foundation
import PirxCore
import Testing
@testable import PirxSession

@Suite struct SettingsStoreTests {
    private func makeDefaults() -> UserDefaults {
        // A path, not a name: a named suite leaves a file in ~/Library/Preferences.
        UserDefaults(suiteName: NSTemporaryDirectory() + "pirx.settings.tests.\(UUID().uuidString)")!
    }

    private func makeLog(_ defaults: UserDefaults) -> ActionLog {
        ActionLog(
            directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
            settings: HistorySettings(defaults: defaults)
        )
    }

    private func entry(_ request: String, daysAgo: Double = 0) -> ActionLogEntry {
        ActionLogEntry(
            timestamp: Date(timeIntervalSinceNow: -daysAgo * 86_400), request: request, action: "Click", result: "done"
        )
    }

    @Test("Faster answers are on until turned off")
    func fasterAnswers() {
        let defaults = makeDefaults()
        #expect(ModelSettings(defaults: defaults).fasterAnswers)
        ModelSettings(defaults: defaults).fasterAnswers = false
        #expect(!ModelSettings(defaults: defaults).fasterAnswers)
    }

    @Test("With history off nothing is added and nothing is lost")
    func historyOff() {
        let defaults = makeDefaults()
        let log = makeLog(defaults)
        log.record(entry("kept"))
        HistorySettings(defaults: defaults).saves = false
        log.record(entry("not saved"))
        #expect(log.entries().map(\.request) == ["kept"])
    }

    @Test("Until the person chooses, a month is kept; clearing empties it")
    func historyByDefault() {
        let log = makeLog(makeDefaults())
        for age in [31.0, 29] { log.record(entry("\(Int(age))", daysAgo: age)) }
        log.expire()
        #expect(log.entries().map(\.request) == ["29"])
        log.clear()
        #expect(log.entries().isEmpty)
    }

    @Test("Old entries go when a limit is set, recent ones stay in order")
    func historyExpires() {
        let defaults = makeDefaults()
        HistorySettings(defaults: defaults).days = nil
        let log = makeLog(defaults)
        for (name, age) in [("old", 40.0), ("week", 8), ("day", 2), ("now", 0)] {
            log.record(entry(name, daysAgo: age))
        }
        log.expire()
        #expect(log.entries().count == 4)
        #expect(log.countOlder(thanDays: 7) == 2)

        HistorySettings(defaults: defaults).days = 30
        // Recording applies the limit too.
        log.record(entry("new"))
        #expect(log.entries().map(\.request) == ["week", "day", "now", "new"])
        HistorySettings(defaults: defaults).days = 1
        log.expire()
        #expect(log.entries().map(\.request) == ["now", "new"])
        log.expire(now: Date(timeIntervalSinceNow: 5 * 86_400))
        #expect(log.entries().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: log.logURL.path))
    }

}
