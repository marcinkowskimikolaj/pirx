import AppKit
import PirxCore
import PirxSession
import SwiftUI

/// Obrazki wszystkich stanów pola, żeby obejrzeć je bez klikania.
@MainActor
enum BarPreview {
    /// Obrazki są w dokumentacji po polsku i po angielsku.
    private static func said(_ polish: String, _ english: String) -> String { AppLanguage.current == .english ? english : polish }
    static func render(to folder: URL) {
        let long = String(repeating: "Anna prosi o przeniesienie spotkania na piątek i pyta o fakturę za grudzień. ", count: 14)
        let states: [(String, BarState)] = [
            ("1-pole", .input), ("2-praca", .working("Klikam „Odpowiedz”")),
            ("3-zgoda", .confirm(question: said("Kliknąć „Wyślij”?", "Click “Send”?"), detail: said("W aplikacji Mail", "In Mail"), yes: said("Wyślij", "Send"), note: nil)),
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
            SavedRequest(name: said("Streść", "Summary"), text: said("Streść to, co jest w oknie na wierzchu, w trzech krótkich zdaniach.", "Summarise the window in front in three short sentences.")),
            SavedRequest(name: said("Poczta", "Mail"), text: said("Otwórz Mail i powiedz, co wymaga odpowiedzi.", "Open Mail and tell me what needs an answer."), when: Schedule(days: .weekly, minute: 540, after: Date(), weekdays: [2])),
            SavedRequest(name: said("Faktura", "Invoice"), text: said("Wystaw fakturę dla {klient} na {kwota} zł", "Make an invoice for {client} for {amount}")),
            SavedRequest(name: said("Dokument", "Document"), text: said("Dodaj {plik} w portalu dostawcy", "Add {file} to the supplier portal"), folder: FolderWatch(path: "~/Downloads", kind: .pdf)),
        ]
        func recent(_ request: String, _ app: String, minutesAgo: Double, use: BrainUse, sent: SentAway, steps: [String] = [], isSession: Bool = false) -> Recent {
            let date = Calendar.current.startOfDay(for: Date()).addingTimeInterval(11 * 3600 - minutesAgo * 60)
            return Recent(request: request, app: app, outcome: .done, date: date, steps: steps.enumerated().map { index, words in
                Recent.Step(words: words, time: date.addingTimeInterval(Double(index * 3)).formatted(.dateTime.hour().minute().second()), isDone: true)
            }, isSession: isSession, use: use, sent: sent)
        }
        let shop = said("sklep", "shop"), settings = said("Ustawienia systemowe", "System Settings")
        Recent.sample = [
            recent("Claude Code · \(shop)", "Google Chrome", minutesAgo: 5, use: BrainUse(tokens: 6200), sent: SentAway(to: "Claude Code", from: ["Google Chrome", L("nazwy plików")], pictures: 1), steps: [
                L("Otwieram \("http://localhost:3000/checkout")"), L("Wpisuję w „\("E-mail")”"), L("Klikam „\(said("Odbiór w sklepie", "Pick up in store"))”"),
                L("Plik „\("logo.png")”"), L("Klikam „\(said("Wyślij zapytanie", "Send request"))”") + L(", za Twoją zgodą"),
            ], isSession: true),
            recent(said("Dołącz umowę najmu do maila do Anny", "Attach the rental agreement to the mail"), "Mail", minutesAgo: 32, use: BrainUse(tokens: 18_400, cached: 13_900), sent: SentAway(to: "Anthropic (Claude)", from: ["Mail"])),
            recent(said("Faktura Nowak, 1200", "Invoice Nowak, 1200"), "Safari", minutesAgo: 70, use: BrainUse(), sent: SentAway()),
            recent("Codex · dashboard", settings, minutesAgo: 95, use: BrainUse(tokens: 2100), sent: SentAway(to: "Codex", from: [settings]), isSession: true),
        ]
        for tab in SettingsTab.allCases {
            let model = SettingsModel(prefs: tab == .requests ? shown : Prefs(), live: LiveSettings(), voice: VoiceInput())
            (model.tab, model.accessibility, model.screen) = (tab, true, true)
            save(NSHostingView(rootView: SettingsView(model: model).frame(width: 1000, height: tab == .places || tab == .start ? 1200 : 980)), .aqua, folder.appendingPathComponent("u-\(tab).png"))
        }
        for (index, note) in ["1. Otwórz menu Plik", "2. Kliknij Eksportuj jako PDF, a potem wybierz folder, w którym ma się znaleźć dokument", "Tutaj"].enumerated() {
            save(NSHostingView(rootView: MarkNote(note).padding(12)), .aqua, folder.appendingPathComponent("z-\(index).png"))
        }
        for (index, state) in [LessonWatcher.State(), .init(last: L("wpisz „\("Nowak")” w \(L("„\(said("Klient", "Client"))”"))"), count: 3), .init(count: 2, problem: .password)].enumerated() {
            let model = LessonBar.Model()
            model.state = state
            save(NSHostingView(rootView: LessonBarView(model: model, finish: {}, cancel: {}).padding(12)), .aqua, folder.appendingPathComponent("n-\(index).png"))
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
