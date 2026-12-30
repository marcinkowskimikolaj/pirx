import Foundation
import PirxSession

/// Zadania obok głównego: każde robi osobna kopia Pirxa, w tle, z własnym paskiem w rogu.
@MainActor
final class Beside {
    /// Numer tej kopii; nil w głównym Pirxie.
    nonisolated static let slot = copySlot
    /// Każda kopia to osobny proces modelu, a Mac ma też inną pracę.
    static let limit = 2
    private var copies: [Int: Process] = [:]

    /// „Osobno: znajdź hotel w Rzymie”. Bez tego słowa polecenie w trakcie pracy jest dopowiedzeniem.
    nonisolated static func request(in text: String) -> String? {
        text.wholeMatch(of: /\s*(?:osobno|równolegle|w międzyczasie|separately|meanwhile)[\s,:]+(.{3,})/.ignoresCase().dotMatchesNewlines()).map { $0.output.1.prefix(1).uppercased() + $0.output.1.dropFirst() }
    }

    /// Fałsz, gdy obok pracuje już tyle, ile może.
    func start(_ request: String) -> Bool {
        guard let slot = (1...Self.limit).first(where: { copies[$0] == nil }), let program = Bundle.main.executableURL else { return false }
        let copy = Process()
        copy.executableURL = program
        // Ustawienia podane przy uruchomieniu (testy, „--widoczny”) mają działać i tam.
        let given = CommandLine.arguments
        let settings = given.indices.dropLast().filter { given[$0].hasPrefix("-pirx.") }.flatMap { [given[$0], given[$0 + 1]] }
        copy.arguments = ["--obok", request] + settings + given.filter { $0 == "--widoczny" }
        copy.environment = ProcessInfo.processInfo.environment.merging(["PIRX_OBOK": "\(slot)"]) { $1 }
        copy.terminationHandler = { _ in Task { @MainActor [weak self] in self?.copies[slot] = nil } }
        guard (try? copy.run()) != nil else { return false }
        copies[slot] = copy
        return true
    }

    /// Kopia dla sesji Claude Code albo Codex. Ścieżka jej gniazda; nil, gdy obok pracuje już tyle, ile może.
    func host(_ client: String, token: String, agents: Prefs.Agents) async -> String? {
        // Ta, która skończyła i tylko pokazuje jeszcze wynik, nie zajmuje miejsca następnej pracy.
        if copies.count >= Self.limit, let over = guests.first(where: { FileManager.default.fileExists(atPath: Self.mark($0).path) }) {
            copies[over]?.terminate()
            for _ in 0..<40 where copies[over] != nil { try? await Task.sleep(for: .milliseconds(25)) }
        }
        guard let slot = (1...Self.limit).first(where: { copies[$0] == nil }), let program = Bundle.main.executableURL else { return nil }
        let copy = Process(), given = CommandLine.arguments
        copy.executableURL = program
        copy.arguments = ["--gosc", client] + given.filter { $0 == "--widoczny" }
        copy.environment = ProcessInfo.processInfo.environment
            .merging(["PIRX_OBOK": "\(slot)", GuestBrain.tokenKey: token, GuestBrain.looksOnlyKey: agents == .look ? "1" : "", GuestBrain.aloneKey: agents == .alone ? "1" : ""]) { $1 }
        copy.terminationHandler = { _ in
            Task { @MainActor [weak self] in
                self?.copies[slot] = nil
                self?.guests.remove(slot)
            }
        }
        let socket = dataFolder.appendingPathComponent("obok-\(slot)/own.sock")
        try? FileManager.default.removeItem(at: socket)
        try? FileManager.default.removeItem(at: Self.mark(slot))
        guard (try? copy.run()) != nil else { return nil }
        copies[slot] = copy
        guests.insert(slot)
        for _ in 0..<200 where !FileManager.default.fileExists(atPath: socket.path) { try? await Task.sleep(for: .milliseconds(50)) }
        return socket.path
    }

    private static func mark(_ slot: Int) -> URL { dataFolder.appendingPathComponent("obok-\(slot)/skonczone") }
    /// Praca tej kopii jest zrobiona, a jej strony zamknięte.
    static func noteFinished() { if let slot { FileManager.default.createFile(atPath: mark(slot).path, contents: nil) } }

    /// Które kopie pracują dla sesji z terminala.
    private var guests: Set<Int> = []
    func stopGuests() { guests.forEach { copies[$0]?.terminate() } }

    func stopAll() { copies.values.forEach { $0.terminate() } }
}
