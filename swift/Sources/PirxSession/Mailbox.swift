import PirxCore
import Foundation

// ---------------------------------------------------------------------------
// Mailbox — the agent's mail, over IMAP
//
// Read only, and by `curl`, which every Mac has: what it needs to log in goes
// in through its input, where no other program can see it.
// ---------------------------------------------------------------------------

public struct Mailbox: Codable, Equatable, Sendable {
    public var address: String
    public var server: String
    /// Read in the browser, where the person is signed in to it, and not over IMAP.
    public var isInBrowser: Bool?
    /// Gmail in the browser, with the newest mails of a site.
    func searchPage(for host: String) -> URL? {
        var page = URLComponents(string: "https://mail.google.com/mail/")!
        page.queryItems = [URLQueryItem(name: "authuser", value: address)]
        page.fragment = "search/" + "newer_than:1d \(Mail.site(host))"
        return page.url
    }
    public init(address: String, server: String = "") {
        self.address = address.trimmingCharacters(in: .whitespaces)
        self.server = server.isEmpty ? Self.server(for: address) : Vault.plainHost(server)
    }

    /// Where the usual providers keep it.
    public static func server(for address: String) -> String {
        let host = Vault.plainHost(String(address.split(separator: "@").last ?? ""))
        return [
            "gmail.com": "imap.gmail.com", "googlemail.com": "imap.gmail.com", "icloud.com": "imap.mail.me.com", "me.com": "imap.mail.me.com", "wp.pl": "imap.wp.pl",
            "o2.pl": "poczta.o2.pl", "onet.pl": "imap.poczta.onet.pl", "interia.pl": "poczta.interia.pl", "yahoo.com": "imap.mail.yahoo.com", "fastmail.com": "imap.fastmail.com",
        ][host] ?? (host.isEmpty ? "" : "imap." + host)
    }

    public struct Failure: Error, Equatable { public let text: String }

    /// The newest mails, the newest first.
    public func newest(_ count: Int = 10, password: String) async throws -> [Mail] {
        let formatter = DateFormatter()
        (formatter.locale, formatter.dateFormat) = (Locale(identifier: "en_US_POSIX"), "d-MMM-yyyy")
        let since = formatter.string(from: Date().addingTimeInterval(-7 * 86400))
        let found = try await run(["url = \"imaps://\(server)/INBOX\"", "request = \"UID SEARCH SINCE \(since)\""], password: password)
        let ids = String(decoding: found, as: UTF8.self).split(whereSeparator: \.isWhitespace).compactMap { Int($0) }.suffix(count).reversed()
        var mails: [Mail] = []
        for id in ids { mails.append(Mail(id: id, raw: try await run(["url = \"imaps://\(server)/INBOX;UID=\(id)\""], password: password))) }
        return mails
    }

    private func run(_ lines: [String], password: String) async throws -> Data {
        guard !server.isEmpty, server.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || ".-".contains($0)) }) else { throw Failure(text: L("Nie znam serwera tej poczty.")) }
        func quoted(_ text: String) -> String { text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") }
        guard !(address + password).contains(where: \.isNewline) else { throw Failure(text: L("Hasło ma znak nowego wiersza.")) }
        let settings = (lines + ["user = \"\(quoted(address)):\(quoted(password))\"", "silent", "max-time = 25", "connect-timeout = 10"]).joined(separator: "\n") + "\n"
        return try await Task.detached {
            let curl = Process(), input = Pipe(), output = Pipe()
            (curl.executableURL, curl.arguments) = (URL(fileURLWithPath: "/usr/bin/curl"), ["-q", "-K", "-"])
            (curl.standardInput, curl.standardOutput, curl.standardError) = (input, output, FileHandle.nullDevice)
            // No proxy of the environment gets to see it.
            curl.environment = ["PATH": "/usr/bin:/bin"]
            try curl.run()
            input.fileHandleForWriting.write(Data(settings.utf8))
            try input.fileHandleForWriting.close()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            curl.waitUntilExit()
            switch curl.terminationStatus {
            case 0: return data
            case 67: throw Failure(text: L("Skrzynka nie przyjęła hasła. Gmail, iCloud i Yahoo chcą hasła aplikacji, nie zwykłego."))
            case 6, 7, 28: throw Failure(text: L("Serwer poczty nie odpowiada."))
            default: throw Failure(text: L("Nie udało się odczytać poczty (\(curl.terminationStatus))."))
            }
        }.value
    }
}

public struct Mail: Sendable, Equatable {
    public let id: Int
    public var from = "", subject = "", date: Date?
    public var text = "", links: [URL] = []

    /// One line of a list in the browser.
    init(line: String) { (id, text) = (0, line) }

    init(id: Int, raw: Data) {
        self.id = id
        let part = Part(raw)
        (from, subject) = (Self.words(part.headers["from"] ?? ""), Self.words(part.headers["subject"] ?? ""))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in ["EEE, d MMM yyyy HH:mm:ss Z", "d MMM yyyy HH:mm:ss Z"] where date == nil {
            formatter.dateFormat = format
            date = formatter.date(from: (part.headers["date"] ?? "").replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression))
        }
        let leaves = part.leaves(), html = leaves.first { $0.type == "text/html" }?.string, plain = leaves.first { $0.type == "text/plain" }?.string
        text = plain.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 } ?? html.map(Self.withoutTags) ?? ""
        let addresses = (html ?? "").matches(of: /href\s*=\s*["']([^"']+)["']/.ignoresCase()).map { String($0.output.1) } + (plain ?? "").matches(of: /https?:\/\/[^\s<>"')\]]+/).map { String($0.output) }
        for address in addresses {
            guard let url = URL(string: address.replacingOccurrences(of: "&amp;", with: "&")), ["http", "https"].contains(url.scheme?.lowercased()), !links.contains(url) else { continue }
            links.append(url)
        }
    }

    /// The host of the sender's address.
    var sender: String { Vault.plainHost(from.split(separator: "@").last.map { String($0.prefix { !">\" ".contains($0) }) } ?? "") }

    /// "github.com" of "mail.github.com", "allegro.com.pl" of "poczta.allegro.com.pl".
    static func site(_ host: String) -> String {
        let host = Vault.plainHost(host), parts = host.split(separator: ".")
        // On these every customer has a name of their own, and one is nothing to another.
        // shortcut: the common ones only, use the Public Suffix List when somebody meets one that is missing.
        if let shared = Self.shared.first(where: { host.hasSuffix("." + $0) }) { return parts.suffix(shared.split(separator: ".").count + 1).joined(separator: ".") }
        let count = parts.count > 2 && parts[parts.count - 1].count == 2 && ["com", "co", "net", "org", "gov", "edu", "ac"].contains(parts[parts.count - 2]) ? 3 : 2
        return parts.suffix(count).joined(separator: ".")
    }

    private static let shared = [
        "a.run.app", "s3.amazonaws.com", "github.io", "gitlab.io", "pages.dev", "workers.dev", "vercel.app", "netlify.app", "web.app", "firebaseapp.com", "appspot.com", "run.app", "herokuapp.com", "onrender.com",
        "fly.dev", "railway.app", "replit.app", "repl.co", "glitch.me", "surge.sh", "ngrok.io", "ngrok.app", "ngrok-free.app", "trycloudflare.com", "azurewebsites.net", "cloudfront.net",
        "amazonaws.com", "myshopify.com", "shoplo.com", "wordpress.com", "blogspot.com", "wixsite.com", "webflow.io", "framer.app", "framer.website", "notion.site", "carrd.co", "substack.com",
        "zendesk.com", "freshdesk.com", "atlassian.net", "sharepoint.com", "lovable.app", "bolt.host", "streamlit.app", "hf.space", "home.pl", "waw.pl", "info.pl", "edu.pl", "biz.pl",
        "org.pl", "net.pl", "gov.pl", "com.pl", "co.uk", "org.uk", "ac.uk", "com.au", "co.jp", "com.br",
    ]

    /// A line of a list of mails with a time of the last 15 minutes: an older code would be the wrong one.
    static func isFresh(_ line: String, now: Date = Date()) -> Bool {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now), minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return line.matches(of: /(?:^|[^\d:])(\d{1,2}):(\d{2})(?:\s?([AaPp])\.?[Mm])?(?=$|[^\d:])/).contains { found in
            guard var hour = Int(found.output.1), let min = Int(found.output.2), hour < 24, min < 60 else { return false }
            if let half = found.output.3?.lowercased() { hour = hour % 12 + (half == "p" ? 12 : 0) }
            return (0...15).contains((minute + 1 - hour * 60 - min + 1440) % 1440)
        }
    }

    /// Sent by that site. A page that wants the code of another one gets none.
    func isFrom(_ host: String) -> Bool { !sender.isEmpty && Self.site(sender) == Self.site(host) }

    /// The code to type: the number next to the word for it.
    var code: String? {
        let lines = ([subject] + text.components(separatedBy: .newlines)).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        func number(_ line: String) -> String? {
            let found = line.matches(of: /(?:^|[^\w-])(\d{3}[ -]\d{3}|\d{4,8})(?=$|[^\w-])/).map { String($0.output.1.filter(\.isNumber)) }
            return found.first { !($0.count == 4 && ($0.hasPrefix("19") || $0.hasPrefix("20"))) }
        }
        let named = lines.indices.filter { lines[$0].contains(/\b(code|kod|kodu|kodem|pin|passcode|otp)\b/.ignoresCase()) }
        // Next to the word, or below it on a line of its own: "1200 sklepów" in between is none.
        for index in named {
            if let number = number(lines[index]) { return number }
            for line in lines[(index + 1)..<min(index + 5, lines.count)] where line.count <= 16 { if let number = number(line) { return number } }
        }
        return nil
    }

    /// The link that confirms the address, when it leads to the site itself.
    func confirmation(for host: String) -> URL? {
        links.first { url in
            guard url.scheme?.lowercased() == "https", let to = url.host(), Self.site(to) == Self.site(host) else { return false }
            return url.absoluteString.contains(/verif|confirm|activat|potwierd|aktyw|token|signup|register/.ignoresCase())
        }
    }

    // MARK: Format

    static func withoutTags(_ html: String) -> String {
        var text = html.replacingOccurrences(of: #"(?is)<(style|script|head)\b.*?</\1>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)<(br|/p|/div|/tr|/h\d|/li|/td)[^>]*>"#, with: "\n", options: .regularExpression)
            .replacingOccurrences(of: #"(?s)<[^>]+>"#, with: "", options: .regularExpression)
        for (name, sign) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&oacute;", "ó"), ("&amp;", "&")] { text = text.replacingOccurrences(of: name, with: sign) }
        return text.replacingOccurrences(of: #"[ \t]*\n\s*"#, with: "\n", options: .regularExpression)
    }

    /// "=?UTF-8?B?...?=" in a header.
    static func words(_ header: String) -> String {
        header.replacingOccurrences(of: #"\?=\s+=\?"#, with: "?==?", options: .regularExpression).replacing(/=\?([^?]+)\?([bBqQ])\?([^?]*)\?=/) { match in
            let data = match.output.2.lowercased() == "b" ? Data(base64Encoded: String(match.output.3)) : quoted(match.output.3.replacingOccurrences(of: "_", with: " "))
            return data.map { string($0, String(match.output.1)) } ?? String(match.output.0)
        }
    }

    fileprivate static func quoted(_ text: String) -> Data {
        var data = Data(), rest = Substring(text.replacingOccurrences(of: "=\r\n", with: "").replacingOccurrences(of: "=\n", with: ""))
        while let sign = rest.first {
            if sign == "=", let byte = UInt8(rest.dropFirst().prefix(2), radix: 16) {
                data.append(byte)
                rest = rest.dropFirst(3)
            } else {
                data.append(contentsOf: String(sign).utf8)
                rest = rest.dropFirst()
            }
        }
        return data
    }

    fileprivate static func string(_ data: Data, _ charset: String) -> String {
        let encoding = CFStringConvertEncodingToNSStringEncoding(CFStringConvertIANACharSetNameToEncoding(charset as CFString))
        return String(data: data, encoding: String.Encoding(rawValue: encoding)) ?? String(decoding: data, as: UTF8.self)
    }

    private struct Part {
        var headers: [String: String] = [:], body = Data()

        init(_ raw: Data) {
            let text = Data(raw.filter { $0 != 13 })
            let end = text.range(of: Data("\n\n".utf8))
            for line in String(decoding: text[..<(end?.lowerBound ?? text.endIndex)], as: UTF8.self).replacingOccurrences(of: #"\n[ \t]+"#, with: " ", options: .regularExpression).split(separator: "\n") {
                let halves = line.split(separator: ":", maxSplits: 1)
                if halves.count == 2, headers[halves[0].lowercased()] == nil { headers[halves[0].lowercased()] = halves[1].trimmingCharacters(in: .whitespaces) }
            }
            if let end { body = Data(text[end.upperBound...]) }
        }

        private var kind: String { headers["content-type"] ?? "text/plain" }
        var type: String { kind.prefix { $0 != ";" }.trimmingCharacters(in: .whitespaces).lowercased() }
        private func value(_ name: String) -> String? {
            kind.range(of: "\(name)=\"?[^\";]+", options: [.regularExpression, .caseInsensitive]).map { kind[$0].drop { $0 != "=" }.dropFirst().trimmingCharacters(in: CharacterSet(charactersIn: "\" ")) }
        }

        func leaves(depth: Int = 0) -> [Part] {
            guard type.hasPrefix("multipart/"), depth < 6, let edge = value("boundary") else { return [self] }
            var parts: [Part] = [], from: Data.Index?, at = body.startIndex
            let mark = Data("--\(edge)".utf8)
            while let next = body.range(of: mark, in: at..<body.endIndex) {
                if let from, from <= next.lowerBound { parts.append(Part(Data(body[from..<next.lowerBound].drop { $0 == 10 }))) }
                (from, at) = (next.upperBound, next.upperBound)
            }
            return parts.flatMap { $0.leaves(depth: depth + 1) }
        }

        var string: String {
            let data: Data
            switch headers["content-transfer-encoding"]?.lowercased() {
            case "base64": data = Data(base64Encoded: body, options: .ignoreUnknownCharacters) ?? Data()
            case "quoted-printable": data = Mail.quoted(String(decoding: body, as: UTF8.self))
            default: data = body
            }
            return Mail.string(data, value("charset") ?? "utf-8")
        }
    }
}
