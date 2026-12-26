import AppKit
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// AppMaps — what a place is like: where to search, how to select much at once
//
// A place is an app, or a site in a browser. Everything works without a map.
// With the person's yes the model looks around once, changing nothing, and
// writes one down. The person sees it and keeps it; only then is it used.
// ---------------------------------------------------------------------------

/// Where Pirx keeps its things. A copy started with PIRX_DANE, as the task tests
/// do, has its own and runs next to the person's.
public let dataFolder = ProcessInfo.processInfo.environment["PIRX_DANE"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Pirx")

/// Sockets, locks and settings files of this one copy. A second copy that works
/// beside the first shares its maps, hints and log, and nothing of these.
public let copyFolder = copySlot.map { dataFolder.appendingPathComponent("obok-\($0)", isDirectory: true) } ?? dataFolder
/// Its number; nil in the first copy.
public let copySlot = ProcessInfo.processInfo.environment["PIRX_OBOK"].flatMap(Int.init)

public struct AppPlace: Codable, Sendable, Equatable {
    /// The host of a site, or the bundle id of an app.
    public var key: String
    public var name: String
    public var bundleId: String
    public init(key: String, name: String, bundleId: String) { (self.key, self.name, self.bundleId) = (key, name, bundleId) }
}

public struct AppMap: Codable, Sendable, Equatable, Identifiable {
    public var place: AppPlace
    public var lines: [String]
    public var made: Date
    public var id: String { place.key }
    public init(place: AppPlace, lines: [String], made: Date) { (self.place, self.lines, self.made) = (place, lines, made) }
}

public final class AppMaps: @unchecked Sendable {
    private struct Saved: Codable {
        var maps: [AppMap] = []
        /// How often a place was offered. Twice is enough.
        var offers: [String: Int] = [:]
        /// In how many requests a map helped.
        var uses: [String: Int]?
    }

    public static let shared = AppMaps()
    static let maxOffers = 2, maxLines = 12, maxLength = 260
    private let file: URL
    private let lock = NSLock()

    public init(file: URL? = nil) {
        self.file = file ?? dataFolder.appendingPathComponent("mapy.json")
    }

    private func read() -> Saved { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved() }
    private func change(_ body: (inout Saved) -> Void) {
        lock.withLock {
            var saved = read()
            body(&saved)
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(saved).write(to: file, options: .atomic)
        }
    }

    public var all: [AppMap] { lock.withLock { read().maps } }
    public func uses(of key: String) -> Int { lock.withLock { read().uses?[key] ?? 0 } }

    public func keep(_ map: AppMap) {
        change { saved in
            saved.maps.removeAll { $0.id == map.id }
            saved.maps.append(map)
        }
    }

    /// Without its map a place is offered again.
    public func remove(_ key: String) {
        change { saved in
            saved.maps.removeAll { $0.id == key }
            saved.offers[key] = nil
        }
    }

    public func noteOffer(_ place: AppPlace) { change { $0.offers[place.key, default: 0] += 1 } }
    public func decline(_ place: AppPlace) { change { $0.offers[place.key] = Self.maxOffers } }

    public func shouldOffer(_ place: AppPlace) -> Bool {
        let saved = lock.withLock { read() }
        return !saved.maps.contains { $0.id == place.key } && saved.offers[place.key, default: 0] < Self.maxOffers
    }

    /// For the prompt; empty without a map.
    func words(for place: AppPlace) -> String {
        guard let map = all.first(where: { $0.id == place.key }) else { return "" }
        change { $0.uses = ($0.uses ?? [:]).merging([place.key: 1], uniquingKeysWith: +) }
        return "\n\n<mapa_miejsca nazwa=\"\(map.place.name)\">\n" + map.lines.joined(separator: "\n") + "\n</mapa_miejsca>"
    }

    /// The lines of a map in what the model said. Nobody's address, and no
    /// link to anywhere else, gets into something that is read every time.
    static func lines(in said: String, of place: AppPlace) -> [String] {
        said.split(whereSeparator: \.isNewline).map { line in
            line.trimmingCharacters(in: CharacterSet(charactersIn: "-*• ").union(.whitespaces)).replacingOccurrences(of: "**", with: "")
        }
        .filter { line in
            guard line.count > 15, line.count <= maxLength, line.prefix(45).contains(":"), !line.contains("<"),
                line.firstMatch(of: /[\w.+-]+@[\w-]+\.\w+/) == nil, !line.contains("]("), !line.contains("www."),
                // Nothing the person could not see when they keep it.
                !line.unicodeScalars.contains(where: { [.format, .control, .privateUse, .surrogate, .unassigned].contains($0.properties.generalCategory) })
            else { return false }
            return line.matches(of: /[A-Za-z]+:\/\/([^\/\s:]+)/).allSatisfy {
                let host = $0.output.1.lowercased()
                return host == place.key || host.hasSuffix("." + place.key)
            }
        }
        .prefix(maxLines).map { $0 }
    }

    static func question(_ place: AppPlace, window: String, shortcuts: [String]) -> String {
        """
        Kalibracja: poznaj miejsce „\(place.name)”, żeby następne polecenia szły tu szybko. Użytkownik niczego teraz nie zleca i niczego nie wolno zmienić.

        Masz do 12 wywołań. Sprawdź na ekranie, zamiast zgadywać:
        - Jest lista z polami wyboru? Zaznacz jeden wiersz (set value=on), zobacz, jakie przyciski się pojawiły, i odznacz go.
        - Jest pole szukania? Wpisz w nie operator, który tu powinien działać (type z submit=true), zobacz, co zostało na liście, sprawdź jeszcze jeden \
        i na koniec przywróć pełną listę pustym szukaniem (type z pustym text i submit=true).
        - Menu i listy rozwijane otwieraj przez click i zamykaj przez press escape.
        Wszystko inne jest zablokowane: ta próba niczego nie zmienia. Połącz to, co widzisz, z tym, co wiesz o tej aplikacji.

        Potem napisz mapę: od 5 do 10 wierszy, każdy w postaci „Temat: jak to zrobić”, do 220 znaków. Tematy, o ile tu pasują:
        Szukanie (gdzie, jakie operatory), Zaznaczanie wielu, Główne działania (dokładne nazwy przycisków, także tych, które pojawiają się po zaznaczeniu), Skróty (tylko pewne), \
        Poruszanie się (części okna, dalsze strony listy), Dodatek (jeśli masz do tej usługi narzędzia, wymień je), Pułapki.
        Pisz tylko o obsłudze: bez treści, nazwisk, adresów i nazw plików. Podaj najkrótszą sprawdzoną drogę do działania na wielu rzeczach naraz. Czego nie sprawdziłeś, oznacz „(niesprawdzone)”. \
        Bez wstępu i bez podsumowania.

        <okno_na_wierzchu>
        \(window)
        </okno_na_wierzchu>
        """ + (shortcuts.isEmpty ? "" : "\n\n<polecenia_menu_ze_skrotami>\n\(shortcuts.joined(separator: "\n"))\n</polecenia_menu_ze_skrotami>")
    }
}

extension RealSession {
    private static func isBrowser(_ bundleId: String) -> Bool { !AppHints.mayLearn(from: bundleId) }

    /// The app or site in the front window of `pid`; nil where Pirx must not work.
    public func place(pid: pid_t) -> AppPlace? {
        guard pid > 0, screenProbeOverride == nil, let app = NSRunningApplication(processIdentifier: pid),
            let bundleId = app.bundleIdentifier, let name = app.localizedName, bundleId != Bundle.main.bundleIdentifier,
            !isOffLimitsForAgents(name: name, bundleId: bundleId)
        else { return nil }
        guard Self.isBrowser(bundleId) else { return AppPlace(key: bundleId, name: name, bundleId: bundleId) }
        return pageHost(pid: pid).map { AppPlace(key: $0, name: $0, bundleId: bundleId) }
    }

    /// The person opened the bar: get the app in front ready to be read.
    public func readyFront() {
        guard let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ownPid else { return }
        wakePage(pid: front.processIdentifier)
    }

    /// The apps and sites that are open and have no map yet, for the person to choose from.
    public func placesToLearn() -> [(place: AppPlace, pid: pid_t)] {
        let known = Set(AppMaps.shared.all.map(\.id))
        return NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.processIdentifier != ownPid }.compactMap { app in
            guard let place = place(pid: app.processIdentifier), !known.contains(place.key), liveSettings.blockedApps[place.bundleId] == nil else { return nil }
            return (place, app.processIdentifier)
        }
    }

    /// The place in front, when a map of it could be offered.
    public func placeToLearn() -> AppPlace? {
        guard let front = NSWorkspace.shared.frontmostApplication, let place = place(pid: front.processIdentifier),
            liveSettings.blockedApps[place.bundleId] == nil, AppMaps.shared.shouldOffer(place)
        else { return nil }
        return place
    }

    /// What is known of the place, once for each request.
    func mapWords(pid: pid_t, turn: ClaudeTurn) -> String {
        guard turn.calibrates == nil, let place = place(pid: pid), turn.isNew(place) else { return "" }
        return AppMaps.shared.words(for: place)
    }

    /// Look around in the place in front and write a map of it, as a request of its own.
    public func calibrate(_ place: AppPlace) {
        let text = "Poznaj: \(place.name)"
        nextCalibration = (text, place)
        replaceRequest(text)
    }

    /// In a calibration only what changes nothing goes through, whatever the model wants.
    func calibrationRefusal(_ call: AgentCall, turn: ClaudeTurn) -> AgentReply? {
        guard turn.countLook() <= 14 else { return AgentReply("Enough. Write the map now.", isError: true) }
        switch call.tool {
        case .look, .screenshot: return nil
        case .press where ["escape", "esc"].contains(call.keys?.lowercased()): return nil
        // Emptying the search again, with the cursor still in it.
        case .press where ["cmd+a", "delete", "backspace", "return", "enter"].contains(call.keys?.lowercased()):
            if PirxCore.focusedField()?.isSearch == true { return nil }
        case .click, .set, .type:
            guard call.risky != true, call.holding == nil else { break }
            if call.tool == .click, call.kind == "hover" { return nil }
            guard call.kind == nil, let id = call.id?.trimmingCharacters(in: CharacterSet(charactersIn: "[] ")),
                let element = agentMemories.memory(of: call.session).control(id)?.element else { break }
            // A menu opens and closes, a row is selected and unselected, a search finds.
            if call.tool == .click, ["AXPopUpButton", "AXMenuButton"].contains(element.role) { return nil }
            if call.tool != .type, namesListItem(element), element.ref?.isInRow == true { return nil }
            if call.tool != .set, fieldRoles.contains(element.role), PirxCore.field(of: element).isSearch { return nil }
        case .steps:
            // Where a key would land is known only when its turn comes.
            guard let steps = call.steps, !steps.contains(where: { $0.tool == .press && $0.keys?.lowercased() != "escape" }) else { break }
            for step in steps { if let refusal = calibrationRefusal(step, turn: turn) { return refusal } }
            return nil
        default: break
        }
        return AgentReply("Not done: a calibration changes nothing. Only look, screenshot, hover, opening a menu, escape, one row of a list and the search field work now.", isError: true)
    }
}
