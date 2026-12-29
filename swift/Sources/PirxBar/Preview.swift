import AppKit
import PirxSession
import SwiftUI

/// Obrazki wszystkich stanów pola, żeby obejrzeć je bez klikania.
@MainActor
enum BarPreview {
    static func render(to folder: URL) {
        let long = String(repeating: "Anna prosi o przeniesienie spotkania na piątek i pyta o fakturę za grudzień. ", count: 14)
        let states: [(String, BarState)] = [
            ("1-pole", .input), ("2-praca", .working("Klikam „Odpowiedz”")),
            ("3-zgoda", .confirm(question: "Kliknąć „Wyślij”?", detail: "W aplikacji Mail", yes: "Wyślij", note: nil)),
            ("4-aplikacja", .permission(app: "Mail", opens: false, note: nil)),
            ("4-dodatek", .consent(addOn: "Gmail", action: "search threads", input: "query: from:anna", reads: true)),
            ("4-dodatek-zmiana", .consent(addOn: "Gmail", action: "send message", input: "body: Cześć Anno, piątek pasuje.\nsubject: Spotkanie\nto: anna@example.com", reads: false)),
            ("5-pauza", .paused(pauseWords("you took over"))),
            ("6-odpowiedz", .answer(request: "O co chodzi w tym mailu?", text: "Anna prosi o przeniesienie jutrzejszego spotkania na piątek o 10:00.", isError: false, isFinal: true)),
            ("7-dluga", .answer(request: "Streść wątek", text: long, isError: false, isFinal: true)),
            ("8-blad", .answer(request: "Streść wątek", text: "Claude nie jest zalogowany. Otwórz Terminal, wpisz „claude” i zaloguj się.", isError: true, isFinal: true)),
        ]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func listening(_ phase: VoiceInput.Phase) -> (BarModel) -> Void { { $0.canListen = true; $0.voice = phase } }
        let voices: [(String, BarState, (BarModel) -> Void)] = [
            ("9-glos", .input, listening(.off)), ("9-slucham", .input, listening(.listening)),
            ("9-zapisuje", .input, listening(.writing)),
            ("10-miejsce", .input, { $0.offer = .learn(AppPlace(key: "mail.google.com", name: "mail.google.com", bundleId: "com.google.Chrome")) }),
            ("10-mapa", .answer(request: "Poznaj: mail.google.com", text: "Szukanie: pole u góry, działa from: i category:promotions\nZaznaczanie wielu: pole „Wybierz” nad listą", isError: false, isFinal: true), {
                $0.offer = .keep(AppMap(place: AppPlace(key: "mail.google.com", name: "mail.google.com", bundleId: "com.google.Chrome"), lines: [], made: Date()))
            }),
            ("10-limit", .answer(request: "Umów wizytę na jutro", text: "Limit Claude jest wyczerpany.", isError: true, isFinal: true), {
                $0.offer = .other(.codex, .init(request: "Umów wizytę na jutro", done: []))
            }),
            ("10-dalej", .consent(addOn: "pirx", action: "dalej", input: "kroki: 40", reads: false), { _ in }),
            ("9-claude", .input, { $0.voiceHint = "Przytrzymaj prawy ⌘ i mów" }),
        ]
        // Przykłady tylko do obrazka: nie dotykają ustawień.
        let shown = Prefs(defaults: UserDefaults(suiteName: "pirx.podglad")!)
        shown.saved = [
            SavedRequest(name: "Streść", text: "Streść to, co jest w oknie na wierzchu, w trzech krótkich zdaniach."),
            SavedRequest(name: "Poczta", text: "Otwórz Mail i powiedz, co wymaga odpowiedzi.", when: Schedule(days: .weekly, minute: 540, after: Date(), weekdays: [2])),
            SavedRequest(text: "Przypomnij mi o herbacie", when: Schedule(days: .once, minute: 0, date: Date().addingTimeInterval(600), after: Date())),
        ]
        for tab in SettingsTab.allCases {
            let model = SettingsModel(prefs: tab == .requests ? shown : Prefs(), live: LiveSettings(), voice: VoiceInput())
            (model.tab, model.accessibility, model.screen) = (tab, true, true)
            save(NSHostingView(rootView: SettingsView(model: model).frame(width: 1000, height: tab == .places ? 1200 : 980)), .aqua, folder.appendingPathComponent("u-\(tab).png"))
        }
        for (index, note) in ["1. Otwórz menu Plik", "2. Kliknij Eksportuj jako PDF, a potem wybierz folder, w którym ma się znaleźć dokument", "Tutaj"].enumerated() {
            save(NSHostingView(rootView: MarkNote(note).padding(12)), .aqua, folder.appendingPathComponent("z-\(index).png"))
        }
        for (look, name) in [(NSAppearance.Name.aqua, "jasny"), (.darkAqua, "ciemny")] {
            for (file, state, prepare) in states.map({ ($0.0, $0.1, { _ in }) }) + voices {
                let model = BarModel()
                model.state = state
                prepare(model)
                save(NSHostingView(rootView: BarView(model: model)), look, folder.appendingPathComponent("\(file)-\(name).png"))
            }
        }
    }

    private static func save(_ host: NSView, _ look: NSAppearance.Name, _ file: URL) {
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: look)
        window.contentView = host
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        // Widoki doczytują stan po pokazaniu.
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        guard let picture = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: picture)
        try? picture.representation(using: .png, properties: [:])?.write(to: file)
    }
}
