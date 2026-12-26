import Foundation
import Testing
@testable import PirxSession

@Suite struct VaultTests {
    private func made(_ name: String, _ host: String, _ user: String = "agent@pirx.pl", usable: Bool = true) -> VaultAccount { VaultAccount(name: name, host: host, user: user, isUsable: usable) }

    @Test("Codes are those of an authenticator app (RFC 6238)")
    func codes() {
        let seed = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
        #expect(TOTP.code(seed: seed, at: Date(timeIntervalSince1970: 59)) == "287082" && TOTP.code(seed: "gezd gnbv gy3t qojq gezd gnbv gy3t qojq", at: Date(timeIntervalSince1970: 1_111_111_109)) == "081804")
        #expect(TOTP.code(seed: "otpauth://totp/X:a@b.pl?secret=\(seed)&digits=8&period=30", at: Date(timeIntervalSince1970: 59)) == "94287082")
        #expect(TOTP.code(seed: "to nie klucz!") == nil && TOTP.code(seed: "") == nil)
    }

    @Test("A password goes to its own site and to no other", arguments: [
        ("github.com", "github.com", true), ("www.github.com", "github.com", true), ("login.github.com", "github.com", true), ("GitHub.com:443", "https://github.com/login", true),
        ("github.com.evil.pl", "github.com", false), ("evilgithub.com", "github.com", false), ("github.co", "github.com", false), ("com", "github.com", false), ("github.com", "login.github.com", false), ("a.com", "com", false),
    ])
    func sites(page: String, host: String, fits: Bool) { #expect(Vault.belongs(page, to: host) == fits) }

    @Test("What is kept comes back, stays when nothing new is given, and never shows in a text")
    func keeping() {
        let vault = Vault(store: .box()), account = made("GitHub", "https://www.github.com/login")
        #expect(vault.save(account, password: "tajne-haslo-1", seed: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"))
        #expect(vault.accounts.first?.host == "github.com" && vault.accounts.first?.hasCodes == true)
        var renamed = account
        renamed.name = "Praca"
        vault.save(renamed)
        #expect(vault.accounts.count == 1 && vault.password(of: renamed) == "tajne-haslo-1" && vault.code(of: renamed)?.count == 6)
        let shown = vault.hidden(in: "pole: tajne-haslo-1, kod \(vault.code(of: renamed) ?? "?")")
        #expect(!shown.contains("tajne") && shown.contains("\u{2022}\u{2022}\u{2022}\u{2022}, kod \u{2022}"))
        vault.delete(renamed)
        #expect(vault.accounts.isEmpty)
    }

    @Test("Pirx's own keychain is unreadable without its key, and one that does not open is put aside")
    func ownBox() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("sejf-\(UUID().uuidString)"), file = folder.appendingPathComponent("sejf.pirx")
        defer { try? FileManager.default.removeItem(at: folder) }
        let key = KeyBox.KeyPlace.box(), first = Vault(store: KeyBox(file: file, key: key).store("konto")), account = made("GitHub", "github.com")
        #expect(first.save(account, password: "tajne-haslo-1"))
        let there = try Data(contentsOf: file)
        #expect(there.range(of: Data("tajne".utf8)) == nil && there.range(of: Data("github".utf8)) == nil)
        #expect((try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int) == 0o600)
        // A second copy of Pirx with the same key reads it; another Mac does not, and loses nothing.
        let second = KeyBox(file: file, key: key)
        #expect(Vault(store: second.store("konto")).password(of: account) == "tajne-haslo-1" && second.store("poczta").all().isEmpty)
        let elsewhere = Vault(store: KeyBox(file: file, key: .box()).store("konto"))
        #expect(elsewhere.accounts.isEmpty && elsewhere.save(made("Nowe", "nowe.pl"), password: "inne-haslo-2") && elsewhere.accounts.count == 1)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).contains { $0.hasPrefix("sejf-nieczytelny") })
    }

    @Test("A locked keychain hides the accounts for now, and what is kept stays where it is")
    func lockedKeychain() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("sejf-\(UUID().uuidString)"), file = folder.appendingPathComponent("sejf.pirx")
        defer { try? FileManager.default.removeItem(at: folder) }
        let key = KeyBox.KeyPlace.box(), account = made("GitHub", "github.com")
        #expect(Vault(store: KeyBox(file: file, key: key).store("konto")).save(account, password: "tajne-haslo-1"))
        let locked = Vault(store: KeyBox(file: file, key: .init(read: { throw KeyBox.Locked() }, save: { _ in false })).store("konto"))
        #expect(locked.accounts.isEmpty && !locked.save(made("Nowe", "nowe.pl"), password: "inne-haslo-2"))
        #expect(Vault(store: KeyBox(file: file, key: key).store("konto")).password(of: account) == "tajne-haslo-1")
    }

    @Test("A model gets only the accounts it may use, and none when it is not clear which")
    func choosing() {
        let vault = Vault(store: .box())
        for account in [made("GitHub", "github.com"), made("Allegro", "allegro.pl"), made("Allegro firma", "allegro.pl", "firma@pirx.pl"), made("Bank", "bank.pl", usable: false)] { vault.save(account, password: "x") }
        #expect(vault.account(named: "github")?.name == "GitHub" && vault.account(named: "github.com")?.name == "GitHub" && vault.account(named: "firma@pirx.pl")?.name == "Allegro firma")
        #expect(vault.account(named: "allegro.pl") == nil && vault.account(named: "Bank") == nil && vault.account(named: "bank.pl") == nil)
    }

    @Test("New passwords have every kind of character and are never the same")
    func passwords() {
        let all = (0..<200).map { _ in Vault.newPassword() }
        #expect(Set(all).count == 200 && all.allSatisfy { $0.count == 20 && $0.contains(where: \.isUppercase) && $0.contains(where: \.isLowercase) && $0.contains(where: \.isNumber) && $0.contains { "-_!@#".contains($0) } })
    }

    private let mail = """
        From: =?UTF-8?B?U2tsZXAgxbvDs8WCdHk=?= <noreply@mail.sklep.com.pl>\r
        Subject: =?utf-8?Q?Tw=C3=B3j_kod?=\r
        Date: Sat, 26 Dec 2026 15:00:00 +0100 (CET)\r
        Content-Type: multipart/alternative; boundary="b1"\r
        \r
        --b1\r
        Content-Type: text/plain; charset=utf-8\r
        Content-Transfer-Encoding: quoted-printable\r
        \r
        Cze=C5=9B=C4=87! W 2026 roku mamy 1200 sklep=C3=B3w.\r
        Tw=C3=B3j kod to:\r
        \r
        493 021\r
        --b1\r
        Content-Type: text/html; charset=utf-8\r
        \r
        <p>Kod</p><a href="https://click.evil.com/verify?t=1">x</a><a href="https://sklep.com.pl/potwierdz?token=abc&amp;x=1">Potwierdź</a>\r
        --b1--\r

        """

    @Test("A mail gives its code and the link of the site that sent it")
    func reading() {
        let letter = Mail(id: 7, raw: Data(mail.utf8))
        #expect(letter.from.hasPrefix("Sklep Żółty") && letter.subject == "Twój kod" && letter.date != nil && letter.text.hasPrefix("Cześć!"))
        #expect(letter.code == "493021" && letter.sender == "mail.sklep.com.pl")
        #expect(letter.isFrom("www.sklep.com.pl") && !letter.isFrom("inny.com.pl") && !letter.isFrom("evil.com"))
        #expect(letter.confirmation(for: "konto.sklep.com.pl")?.absoluteString == "https://sklep.com.pl/potwierdz?token=abc&x=1" && letter.confirmation(for: "inny.pl") == nil)
    }

    @Test("Numbers that are no codes are left alone")
    func noCode() {
        func letter(_ text: String) -> Mail { Mail(id: 1, raw: Data("Subject: Hej\n\n\(text)".utf8)) }
        #expect(letter("Zamówienie 12345678 wysłane").code == nil && letter("Your code is 4821").code == "4821" && letter("Kod rabatowy ważny do 2026").code == nil && letter("PIN: 777123.").code == "777123")
    }

    @Test("The mailbox in the browser is searched for the site, and a line of its list gives the code")
    func inBrowser() {
        let page = Mailbox(address: "agent@gmail.com").searchPage(for: "login.sklep.com.pl")?.absoluteString ?? ""
        #expect(page.hasPrefix("https://mail.google.com/mail/?authuser=agent@gmail.com#search/") && page.contains("sklep.com.pl"))
        #expect(Mail(line: "- row \u{201C}nieprzeczytane, Sklep, Twój kod logowania, 18:22, Kod: 739104. Ważny 10 minut\u{201D}").code == "739104")
    }

    @Test("Only a mail of the last minutes gives a code from a list")
    func freshLine() {
        let now = Calendar.current.date(bySettingHour: 18, minute: 30, second: 0, of: Date())!
        #expect(Mail.isFresh("Sklep, Twój kod: 739104, 18:22", now: now) && Mail.isFresh("Shop, your code 739104, 6:29 PM", now: now))
        #expect(!Mail.isFresh("Sklep, Twój kod: 739104, 17:05", now: now) && !Mail.isFresh("Sklep, Twój kod: 739104, 24 gru", now: now))
    }

    @Test("On a shared domain every customer is a site of their own", arguments: [
        ("dobra.github.io", "dobra.github.io"), ("a.b.vercel.app", "b.vercel.app"), ("poczta.allegro.com.pl", "allegro.com.pl"), ("mail.github.com", "github.com"), ("github.io", "github.io"), ("moja-abc.a.run.app", "moja-abc.a.run.app"),
    ])
    func sharedDomains(host: String, site: String) { #expect(Mail.site(host) == site) }

    @Test("An account that was asked for is not asked about again", arguments: [
        ("Załóż mi konto w tym sklepie", true), ("zaloguj mnie na GitHuba", true), ("sign me in to GitHub", true), ("Wpisz kod z maila", true), ("Streść tę stronę", false), ("Znajdź tani lot", false),
    ])
    func asked(request: String, asks: Bool) { #expect(Vault.isAskedFor(request) == asks) }

    @Test("Where the usual mailboxes are", arguments: [("a@gmail.com", "imap.gmail.com"), ("a@wp.pl", "imap.wp.pl"), ("a@firma.pl", "imap.firma.pl"), ("", "")])
    func servers(address: String, server: String) { #expect(Mailbox.server(for: address) == server) }

    @Test("Without an account, a page or a mailbox the tools say what is missing, and none of them offers a password")
    func tools() {
        let names = AgentRelay.guestTools.compactMap { $0["name"] as? String }
        #expect(Set(["accounts", "sign_in", "new_account", "confirm", "mail"]).isSubset(of: names))
        let said = String(decoding: (try? JSONSerialization.data(withJSONObject: AgentRelay.vaultTools)) ?? Data(), as: UTF8.self)
        #expect(!said.contains("\"password\""))
    }
}
