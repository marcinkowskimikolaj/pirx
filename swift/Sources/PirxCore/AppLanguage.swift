import Foundation

/// The words a person reads are written in Polish in the code. `assets/jezyki/en.json` holds the same in English,
/// with `{}` where a value goes ( `{0}`, `{1}` when the order differs).
public enum AppLanguage: String, CaseIterable, Sendable {
    case polish = "pl", english = "en"

    /// What the person chose, or the language of their Mac. Read once: a change takes a restart.
    public static let current: AppLanguage = {
        // The tests check the Polish words on every Mac.
        if ProcessInfo.processInfo.processName.contains("test") { return .polish }
        if let chosen = UserDefaults.standard.string(forKey: "pirx.language").flatMap(AppLanguage.init) { return chosen }
        return Locale.preferredLanguages.first?.hasPrefix("pl") == false ? .english : .polish
    }()

    public var locale: Locale { Locale(identifier: self == .polish ? "pl_PL" : "en_GB") }

    static let words: [String: String] = {
        guard current == .english else { return [:] }
        let inside = Bundle.main.resourceURL?.appendingPathComponent("jezyki/en.json")
        let file = inside.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil } ?? repoRoot().appendingPathComponent("assets/jezyki/en.json")
        return (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))) ?? [:]
    }()
}

/// Text with values in it, kept apart so that the text can be looked up.
public struct Phrase: ExpressibleByStringInterpolation {
    public struct StringInterpolation: StringInterpolationProtocol {
        var key = "", polish = "", values: [String] = []
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ text: String) { key += text; polish += text }
        public mutating func appendInterpolation<T>(_ value: T) {
            let text = String(describing: value)
            key += "{}"; polish += text; values.append(text)
        }
    }

    let key: String, polish: String, values: [String]
    public init(stringLiteral text: String) { (key, polish, values) = (text, text, []) }
    public init(stringInterpolation text: StringInterpolation) { (key, polish, values) = (text.key, text.polish, text.values) }

    func text(in words: [String: String]) -> String {
        guard let found = words[key] else { return polish }
        var text = "", rest = Substring(found), next = 0
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let inside = rest[rest.index(after: open)..<close], at = Int(inside) ?? next
            text += rest[..<open] + (values.indices.contains(at) ? values[at] : "")
            next = at + 1
            rest = rest[rest.index(after: close)...]
        }
        return text + rest
    }
}

/// The text in the language of the person.
public func L(_ phrase: Phrase) -> String { phrase.text(in: AppLanguage.words) }
