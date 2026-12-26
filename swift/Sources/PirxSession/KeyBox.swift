import CryptoKit
import Foundation
import Security

// ---------------------------------------------------------------------------
// KeyBox — Pirx's own keychain
//
// One file, sealed with AES-GCM. Accounts, the mailbox and the key of the
// person's model are in it, and none of them turns up among the passwords in
// the keychain of macOS. That one holds a single entry: the key of this file,
// which only opens on this Mac while the person is signed in.
// ---------------------------------------------------------------------------

public final class KeyBox: @unchecked Sendable {
    /// A copy with data of its own, as the tests have, keeps the key next to them: its signature changes with every
    /// build, and macOS would ask the person each time.
    public static let own = KeyBox(
        file: dataFolder.appendingPathComponent("sejf.pirx"),
        key: ProcessInfo.processInfo.environment["PIRX_DANE"] == nil ? .inKeychain(service: "pl.simplify.pirx.sejf") : .inFile(dataFolder.appendingPathComponent("klucz-proby"))
    )

    struct Locked: Error {}
    /// Where the key of the file is kept.
    struct KeyPlace: Sendable {
        /// nil in it: there is no key yet. `Locked`: there is one that cannot be read now.
        var read: @Sendable () throws -> Data?
        var save: @Sendable (Data) -> Bool
    }

    private let file: URL, place: KeyPlace, lock = NSLock()
    private var known: SymmetricKey?

    init(file: URL, key: KeyPlace) { (self.file, place) = (file, key) }

    private func key(making: Bool) throws -> SymmetricKey? {
        if let known { return known }
        if let data = try place.read(), data.count == 32 { known = SymmetricKey(data: data) } else if making {
            let new = SymmetricKey(size: .bits256)
            guard place.save(new.withUnsafeBytes { Data($0) }) else { return nil }
            known = new
        }
        return known
    }

    /// nil: there is a file, and its key does not open it.
    private func read() throws -> [String: Data]? {
        guard let sealed = try? Data(contentsOf: file) else { return FileManager.default.fileExists(atPath: file.path) ? nil : [:] }
        guard let key = try key(making: false), let box = try? AES.GCM.SealedBox(combined: sealed), let plain = try? AES.GCM.open(box, using: key) else { return nil }
        return try? JSONDecoder().decode([String: Data].self, from: plain)
    }

    /// The copies that work beside the first change the same file.
    private func change(_ body: (inout [String: Data]) -> Void) -> Bool {
        lock.withLock {
            let folder = file.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let guardFile = open(file.path + ".lock", O_CREAT | O_RDWR, 0o600)
            defer { if guardFile >= 0 { close(guardFile) } }
            if guardFile >= 0 { flock(guardFile, LOCK_EX) }
            var items: [String: Data]
            // The keychain is locked, or the person said no this time: the file is good and stays.
            guard let opened = try? read() as [String: Data]?? else { return false }
            if let there = opened { items = there } else {
                // From another Mac, or its key is gone: it is put aside, never written over.
                guard (try? FileManager.default.moveItem(at: file, to: folder.appendingPathComponent("sejf-nieczytelny-\(Int(Date().timeIntervalSince1970)).pirx"))) != nil else { return false }
                items = [:]
            }
            body(&items)
            guard let key = try? key(making: true), let plain = try? JSONEncoder().encode(items), let sealed = try? AES.GCM.seal(plain, using: key).combined else { return false }
            let next = folder.appendingPathComponent(".sejf-\(UUID().uuidString)")
            guard FileManager.default.createFile(atPath: next.path, contents: sealed, attributes: [.posixPermissions: 0o600]) else { return false }
            guard rename(next.path, file.path) == 0 else { try? FileManager.default.removeItem(at: next); return false }
            return true
        }
    }

    func item(_ id: String) -> Data? { lock.withLock { (try? read())?[id] } }
    func put(_ id: String, _ data: Data?) -> Bool { change { $0[id] = data } }

    /// The part of it whose names begin with `part`.
    func store(_ part: String) -> Vault.Store {
        Vault.Store(
            all: { [self] in lock.withLock { (try? read()) ?? [:] }.filter { $0.key.hasPrefix(part + ".") }.map(\.value) },
            put: { [self] in put("\(part).\($0)", $1) }, drop: { [self] in _ = put("\(part).\($0)", nil) }
        )
    }
}

extension KeyBox.KeyPlace {
    static func inKeychain(service: String) -> Self {
        nonisolated(unsafe) let place: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "klucz"]
        return Self(
            read: {
                var found: CFTypeRef?
                switch SecItemCopyMatching(place.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &found) {
                case errSecSuccess: return found as? Data
                case errSecItemNotFound: return nil
                default: throw KeyBox.Locked()
                }
            },
            save: { data in
                let item = place.merging([kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly, kSecAttrLabel as String: "Sejf Pirxa"]) { $1 }
                return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
            }
        )
    }

    static func inFile(_ file: URL) -> Self {
        Self(
            read: { try? Data(contentsOf: file) },
            save: { data in
                try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                return FileManager.default.createFile(atPath: file.path, contents: data, attributes: [.posixPermissions: 0o600])
            }
        )
    }

    /// In memory, for tests.
    static func box() -> Self {
        final class Box: @unchecked Sendable { var data: Data? }
        let box = Box()
        return Self(read: { box.data }, save: { box.data = $0; return true })
    }
}

/// The keychain of macOS, where a person keeps their own passwords. Pirx puts something there only when they say so.
public enum AppleKeychain {
    public static func add(host: String, user: String, password: String) -> Bool {
        let place: [String: Any] = [
            kSecClass as String: kSecClassInternetPassword, kSecAttrServer as String: host, kSecAttrAccount as String: user, kSecAttrProtocol as String: kSecAttrProtocolHTTPS,
        ]
        let new: [String: Any] = [kSecValueData as String: Data(password.utf8), kSecAttrLabel as String: host]
        if SecItemUpdate(place as CFDictionary, new as CFDictionary) == errSecSuccess { return true }
        return SecItemAdd(place.merging(new) { $1 } as CFDictionary, nil) == errSecSuccess
    }
}
