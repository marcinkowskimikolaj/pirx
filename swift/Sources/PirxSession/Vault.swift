import CryptoKit
import Foundation

// ---------------------------------------------------------------------------
// Vault — accounts of the agent, in Pirx's own keychain (KeyBox)
//
// A model gets to know the name, the site and the login of an account, never
// its password or codes: Pirx itself puts those into the page, and only into a
// page of the site they belong to. What leaves Pirx is searched for them once
// more (`hidden(in:)`).
// ---------------------------------------------------------------------------

public struct VaultAccount: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var name: String
    /// "github.com": also good for its subdomains.
    public var host: String
    public var user: String
    /// Whether a model may have Pirx use it.
    public var isUsable = true
    /// Made by the agent, not entered by the person.
    public var isByAgent = false
    public var made = Date()
    public var hasCodes = false

    public init(name: String, host: String, user: String, isUsable: Bool = true, isByAgent: Bool = false) {
        (self.name, self.host, self.user, self.isUsable, self.isByAgent) = (name, Vault.plainHost(host), user, isUsable, isByAgent)
    }
}

public struct Vault: Sendable {
    public struct Secret: Codable, Sendable { var account: VaultAccount, password: String, seed: String? }
    /// Where the entries are: the box of Pirx, or one of a test.
    public struct Store: Sendable {
        var all: @Sendable () -> [Data]
        var put: @Sendable (String, Data) -> Bool
        var drop: @Sendable (String) -> Void
    }

    let store: Store
    init(store: Store) { self.store = store }

    private var secrets: [Secret] { store.all().compactMap { try? JSONDecoder().decode(Secret.self, from: $0) } }
    public var accounts: [VaultAccount] { secrets.map(\.account).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }

    /// An empty `password` or `seed` keeps the one there is.
    @discardableResult
    public func save(_ account: VaultAccount, password: String = "", seed: String = "") -> Bool {
        let old = secrets.first { $0.account.id == account.id }
        var secret = Secret(account: account, password: password.isEmpty ? old?.password ?? "" : password, seed: seed.isEmpty ? old?.seed : seed)
        secret.account.hasCodes = secret.seed.flatMap { TOTP.code(seed: $0) } != nil
        guard let data = try? JSONEncoder().encode(secret) else { return false }
        return store.put(account.id, data)
    }
    public func delete(_ account: VaultAccount) { store.drop(account.id) }
    /// Into the keychain of macOS, by a click of the person. It leaves this one, unless its codes are needed here.
    public func moveToApple(_ account: VaultAccount) -> Bool {
        guard let password = password(of: account), !password.isEmpty, AppleKeychain.add(host: account.host, user: account.user, password: password) else { return false }
        if !account.hasCodes { delete(account) }
        return true
    }
    /// For the person alone: copied by a click in the window of Pirx.
    public func password(of account: VaultAccount) -> String? { secrets.first { $0.account.id == account.id }?.password }
    func code(of account: VaultAccount, at date: Date = Date()) -> String? { secrets.first { $0.account.id == account.id }?.seed.flatMap { TOTP.code(seed: $0, at: date) } }

    /// The account a model means, by its name, login or site.
    func account(named text: String) -> VaultAccount? {
        let wanted = text.trimmingCharacters(in: .whitespaces).lowercased(), usable = accounts.filter(\.isUsable)
        let exact = usable.filter { $0.name.lowercased() == wanted }
        let found = exact.isEmpty ? usable.filter { $0.host == Self.plainHost(wanted) || $0.user.lowercased() == wanted } : exact
        return found.count == 1 ? found[0] : nil
    }

    /// `text` without any password, seed or code of now that is in it.
    public func hidden(in text: String) -> String {
        var text = text
        for secret in secrets {
            for word in [secret.password, secret.seed ?? "", secret.seed.flatMap { TOTP.code(seed: $0) } ?? ""] where word.count >= 6 {
                // In an address the signs of a password are written another way.
                for shape in Set([word, word.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? word]) { text = text.replacingOccurrences(of: shape, with: "\u{2022}\u{2022}\u{2022}\u{2022}") }
            }
        }
        return text
    }

    // MARK: Sites

    public static func plainHost(_ text: String) -> String {
        var host = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let from = host.range(of: "://") { host = String(host[from.upperBound...]) }
        host = String(host.prefix { !"/:?#".contains($0) })
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// Whether a page of `page` may be given what belongs to `host`: the site itself or a part of it, and never the other way round.
    static func belongs(_ page: String, to host: String) -> Bool {
        let page = plainHost(page), host = plainHost(host)
        return !host.isEmpty && page == host || host.contains(".") && page.hasSuffix("." + host)
    }

    // MARK: Passwords

    /// 20 characters every site takes: no look-alikes, one of each kind for certain.
    public static func newPassword(length: Int = 20) -> String {
        let kinds = ["ABCDEFGHJKLMNPQRSTUVWXYZ", "abcdefghijkmnopqrstuvwxyz", "23456789", "-_!@#"].map(Array.init)
        var random = SystemRandomNumberGenerator()
        var characters = kinds.compactMap { $0.randomElement(using: &random) }
        let all = kinds.flatMap { $0 }
        while characters.count < length { characters.append(all.randomElement(using: &random)!) }
        return String(characters.shuffled(using: &random))
    }
}

extension Vault.Store {
    /// In memory, for tests.
    static func box() -> Self {
        final class Box: @unchecked Sendable { let lock = NSLock(); var items: [String: Data] = [:] }
        let box = Box()
        return Self(
            all: { box.lock.withLock { Array(box.items.values) } },
            put: { id, data in box.lock.withLock { box.items[id] = data }; return true },
            drop: { id in box.lock.withLock { box.items[id] = nil } }
        )
    }
}

/// The six digits of an authenticator app (RFC 6238).
public enum TOTP {
    /// `seed`: the letters a site shows, or the whole "otpauth://" address of its picture.
    public static func code(seed: String, at date: Date = Date()) -> String? {
        var letters = seed, digits = 6, period = 30
        if let address = URLComponents(string: seed), address.scheme == "otpauth" {
            func value(_ name: String) -> String? { address.queryItems?.first { $0.name == name }?.value }
            guard let given = value("secret"), (value("algorithm") ?? "SHA1").uppercased() == "SHA1" else { return nil }
            (letters, digits, period) = (given, value("digits").flatMap(Int.init) ?? 6, value("period").flatMap(Int.init) ?? 30)
        }
        guard let key = base32(letters), key.count >= 10, (6...8).contains(digits), period > 0 else { return nil }
        var count = UInt64(max(date.timeIntervalSince1970, 0) / Double(period)).bigEndian
        let hash = Array(HMAC<Insecure.SHA1>.authenticationCode(for: Data(bytes: &count, count: 8), using: SymmetricKey(data: key)))
        let at = Int(hash[19] & 0x0F)
        let number = hash[at..<at + 4].reduce(UInt32(0)) { $0 << 8 | UInt32($1) } & 0x7FFF_FFFF
        let text = String(number % UInt32(pow(10, Double(digits))))
        return String(repeating: "0", count: digits - text.count) + text
    }

    static func base32(_ text: String) -> Data? {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var bits = 0, held: UInt32 = 0, data = Data()
        for character in text.uppercased() where !" -=".contains(character) {
            guard let value = alphabet.firstIndex(of: character) else { return nil }
            held = (held << 5 | UInt32(value)) & 0xFFFF
            bits += 5
            if bits >= 8 {
                bits -= 8
                data.append(UInt8(truncatingIfNeeded: held >> UInt32(bits)))
            }
        }
        return data
    }
}
