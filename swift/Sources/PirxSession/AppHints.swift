import AppKit
import Foundation

// ---------------------------------------------------------------------------
// AppHints — what was learned the hard way
//
// After a request that took detours, the model says in one sentence what would
// have been quicker. The next request in that app starts with it. Nobody waits
// for this: it is asked when the answer already shows.
// ---------------------------------------------------------------------------

public final class AppHints: @unchecked Sendable {
    public struct Hint: Codable, Sendable, Equatable, Identifiable {
        public var id = UUID()
        public var app: String
        public var bundleId: String
        public var text: String
        /// Only what the person kept is given to the model: a page or a mail
        /// it has read could otherwise plant something here for good.
        public var isKept = false
        /// Written by the person, not learned.
        public var isOwn: Bool?
    }

    public static let shared = AppHints()
    static let perApp = 6, maxLength = 220
    private let file: URL
    private let lock = NSLock()

    public init(file: URL? = nil) {
        self.file = file ?? dataFolder.appendingPathComponent("wskazowki.json")
    }

    public var all: [Hint] { lock.withLock { read() } }
    private func read() -> [Hint] { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([Hint].self, from: $0) } ?? [] }

    private func write(_ hints: [Hint]) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(hints).write(to: file, options: .atomic)
    }

    /// Keeps the newest few for each app. Anything but one short sentence is no hint.
    func add(_ said: String, app: String, bundleId: String) {
        let text = said.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count > 15, text.count <= Self.maxLength, !text.contains(where: \.isNewline), !text.contains("http") else { return }
        lock.withLock {
            var hints = read().filter { $0.bundleId != bundleId || $0.text != text || $0.isOwn == true }
            hints.append(Hint(app: app, bundleId: bundleId, text: text))
            let old = hints.filter { $0.bundleId == bundleId && $0.isOwn != true }.dropLast(Self.perApp).map(\.id)
            write(hints.filter { !old.contains($0.id) })
        }
    }

    /// What the person wants done in their own way there. `key`: the app, or the host of a site.
    public func write(_ text: String, app: String, key: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        lock.withLock { write(read() + [Hint(app: app, bundleId: key, text: String(text.prefix(400)), isKept: true, isOwn: true)]) }
    }

    public func remove(_ id: UUID) { lock.withLock { write(read().filter { $0.id != id }) } }

    public func keep(_ id: UUID) {
        lock.withLock { write(read().map { hint in
            var hint = hint
            if hint.id == id { hint.isKept = true }
            return hint
        }) }
    }

    /// For the prompt; empty when there are none.
    func words(for bundleId: String?, site: String? = nil) -> String {
        let all = all.filter { $0.isKept && ($0.bundleId == bundleId || site != nil && $0.bundleId == site) }
        let own = all.filter { $0.isOwn == true }, hints = all.filter { $0.isOwn != true }
        let wishes = own.isEmpty ? "" : "\n\nZasady użytkownika dla \(own[0].app), trzymaj się ich:\n" + own.map { "- " + $0.text }.joined(separator: "\n")
        guard !hints.isEmpty else { return wishes }
        return wishes + "\n\nTwoje wskazówki z wcześniejszych zadań w aplikacji \(hints[0].app) (mogą być nieaktualne):\n" + hints.map { "- " + $0.text }.joined(separator: "\n")
    }

    /// Only from native apps: a web page could plant something here.
    static func mayLearn(from bundleId: String) -> Bool {
        guard let page = URL(string: "https://example.com") else { return false }
        return !NSWorkspace.shared.urlsForApplications(toOpen: page).contains { Bundle(url: $0)?.bundleIdentifier == bundleId }
    }

    static let question = """
        Polecenie jest skończone i użytkownik już ma odpowiedź. Jeśli w tej aplikacji coś poszło okrężną drogą albo nie zadziałało za pierwszym razem, \
        napisz jedno zdanie (do 200 znaków), jak następnym razem zrobić to szybciej. Tylko o obsłudze aplikacji: skrót, polecenie menu, działający skrypt. \
        Bez treści dokumentów, nazwisk, adresów i nazw plików. Jeśli nie ma czego zapisać, odpowiedz: NIC. Nie używaj narzędzi.
        """
}
