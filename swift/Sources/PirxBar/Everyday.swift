import AppKit
import PirxCore
import PirxSession

/// Drobiazgi, do których nie trzeba modelu ani zgody: dźwięk, okna, notatki o człowieku.
enum Everyday: Equatable {
    enum Place { case left, right, whole, middle, hidden }
    enum Media: Int32 { case play = 16, next = 17, previous = 18 }

    /// Zmiana o tyle punktów na sto; `volumeTo`: dokładnie tyle.
    case volume(by: Int), volumeTo(Int), mute(Bool)
    case media(Media)
    case window(Place)
    case lock, picture
    case remember(String), remind(String)

    private static let phrases: [String: Everyday] = {
        let all: [(Everyday, [String])] = [
            (.volume(by: 12), ["glosniej", "podglosnij", "zrob glosniej"]), (.volume(by: -12), ["ciszej", "przycisz", "scisz", "zrob ciszej"]),
            (.mute(true), ["wycisz", "wycisz dzwiek", "wylacz dzwiek"]), (.mute(false), ["wlacz dzwiek", "odcisz", "wylacz wyciszenie"]),
            (.media(.play), ["pauza", "zatrzymaj muzyke", "wznow muzyke", "wlacz muzyke", "graj", "graj dalej", "odtwarzaj"]),
            (.media(.next), ["nastepny utwor", "nastepna piosenka", "kolejny utwor", "kolejna piosenka"]), (.media(.previous), ["poprzedni utwor", "poprzednia piosenka"]),
            (.window(.left), ["okno na lewo", "okno w lewo", "okno po lewej", "okno na lewa polowe"]), (.window(.right), ["okno na prawo", "okno w prawo", "okno po prawej", "okno na prawa polowe"]),
            (.window(.whole), ["okno na caly ekran", "powieksz okno", "okno na cale"]), (.window(.middle), ["okno na srodek", "wysrodkuj okno"]), (.window(.hidden), ["zminimalizuj okno", "schowaj okno", "zwin okno"]),
            (.lock, ["zablokuj ekran", "zablokuj maca", "zablokuj komputer"]), (.picture, ["zrob zrzut ekranu", "zrzut ekranu", "zrob screenshot"]),
        ]
        return Dictionary(uniqueKeysWithValues: all.flatMap { command, said in said.map { ($0, command) } })
    }()

    static func parse(_ text: String) -> Everyday? {
        if let command = phrases[foldedWords(text).filter { !["prosze", "teraz"].contains($0) }.joined(separator: " ")] { return command }
        if let match = text.wholeMatch(of: /\s*(?:ustaw\s+)?głośność\s+(?:na\s+)?(\d{1,3})\s*(?:%|procent)?\s*\.?/.ignoresCase()), let level = Int(match.output.1), level <= 100 { return .volumeTo(level) }
        if let match = text.wholeMatch(of: /\s*zapamiętaj(?:,?\s+że|:)\s+(.{4,400}?)\s*/.ignoresCase().dotMatchesNewlines()) { return .remember(String(match.output.1)) }
        return nil
    }

    /// Przypomnienie rusza samo o swojej porze i nie ma w nim nic do zrobienia. Wypowiedziane teraz jest zwykłym poleceniem.
    static func reminder(_ text: String) -> Everyday? {
        text.wholeMatch(of: /\s*przypomnij\s+mi[,:]?\s+(.+)/.ignoresCase().dotMatchesNewlines()).map { .remind(String($0.output.1)) }
    }

    /// Co powiedzieć po wykonaniu.
    @MainActor
    func run(_ prefs: Prefs) async -> String {
        switch self {
        case .volume(let step):
            return await Self.volume("set volume output volume ((output volume of (get volume settings)) + (\(step)))")
        case .volumeTo(let level):
            return await Self.volume("set volume output volume \(level)")
        case .mute(let isOn):
            return await Self.volume("set volume output muted \(isOn)")
        case .media(let key):
            Self.press(key)
            return key == .play ? "Pauza albo dalej" : key == .next ? "Następny" : "Poprzedni"
        case .window(let place):
            return Self.move(to: place) ? "Gotowe" : "To okno nie daje się przesunąć."
        case .lock:
            // ⌃⌘Q, skrót systemu.
            for isDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: 12, keyDown: isDown)
                event?.flags = [.maskCommand, .maskControl]
                event?.post(tap: .cghidEventTap)
            }
            return "Blokuję ekran"
        case .picture:
            let name = "Zrzut \(Date().formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)", locale: nil, timeZone: .current, calendar: .current))).png"
            let file = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0].appendingPathComponent(name)
            _ = await Self.output(of: "/usr/sbin/screencapture", ["-x", file.path])
            return FileManager.default.fileExists(atPath: file.path) ? "Na Biurku: \(name)" : "Nie udało się. Włącz „Obraz okna” w Konfiguracji, w części Zgody."
        case .remember(let fact):
            let line = fact.prefix(1).uppercased() + fact.dropFirst()
            prefs.about = prefs.about.isEmpty ? line : prefs.about + "\n" + line
            return "Zapamiętane. Zmienisz to w Konfiguracji, w części O Tobie."
        case .remind(let what):
            NSSound(named: "Glass")?.play()
            return "Przypomnienie: \(what)"
        }
    }

    private static func volume(_ change: String) async -> String {
        let said = await output(of: "/usr/bin/osascript", ["-e", change, "-e", "set now to get volume settings", "-e", "return (output volume of now as text) & \" \" & (output muted of now as text)"])
        let parts = said.split(separator: " ")
        guard parts.count == 2 else { return "Tego wyjścia dźwięku nie da się ustawić." }
        return parts[1] == "true" ? "Wyciszone" : "Głośność \(parts[0])%"
    }

    private static func output(of program: String, _ arguments: [String]) async -> String {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process(), pipe = Pipe()
                (process.executableURL, process.arguments, process.standardOutput, process.standardError) = (URL(fileURLWithPath: program), arguments, pipe, FileHandle.nullDevice)
                guard (try? process.run()) != nil else { return done.resume(returning: "") }
                let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                process.waitUntilExit()
                done.resume(returning: text.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
    }

    /// Klawisz multimedialny: steruje tym, co akurat gra.
    private static func press(_ key: Media) {
        for state in [0xA, 0xB] {
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state) << 8), timestamp: 0, windowNumber: 0, context: nil,
                subtype: 8, data1: Int(key.rawValue) << 16 | state << 8, data2: -1
            )
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    @MainActor
    private static func move(to place: Place) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication else { return false }
        let app = AXUIElementCreateApplication(front.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 1)
        var found: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &found) == .success, let found, CFGetTypeID(found) == AXUIElementGetTypeID() else { return false }
        let window = found as! AXUIElement
        if place == .hidden { return AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue) == .success }
        guard let now = AXActions.frame(of: AXRef(window)), let main = NSScreen.screens.first else { return false }
        // Dostępność liczy od lewego górnego rogu głównego ekranu, AppKit od dolnego.
        func flipped(_ rect: CGRect) -> CGRect { CGRect(x: rect.minX, y: main.frame.maxY - rect.maxY, width: rect.width, height: rect.height) }
        let middle = CGPoint(x: now.midX, y: now.midY)
        let room = flipped((NSScreen.screens.first { flipped($0.frame).contains(middle) } ?? main).visibleFrame)
        var frame = frame(place, of: now.size, in: room)
        guard let position = AXValueCreate(.cgPoint, &frame.origin), let size = AXValueCreate(.cgSize, &frame.size) else { return false }
        // Dwa razy: duże okno nie zmieści się w nowym miejscu, dopóki nie zmaleje.
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, size)
        let moved = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position) == .success
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, size)
        return moved
    }

    static func frame(_ place: Place, of size: CGSize, in room: CGRect) -> CGRect {
        let half = CGSize(width: (room.width / 2).rounded(), height: room.height)
        return switch place {
        case .left: CGRect(origin: room.origin, size: half)
        case .right: CGRect(origin: CGPoint(x: room.minX + half.width, y: room.minY), size: CGSize(width: room.width - half.width, height: room.height))
        case .middle:
            CGRect(x: (room.midX - min(size.width, room.width) / 2).rounded(), y: (room.midY - min(size.height, room.height) / 2).rounded(), width: min(size.width, room.width), height: min(size.height, room.height))
        case .whole, .hidden: room
        }
    }
}
