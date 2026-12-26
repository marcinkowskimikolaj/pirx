import PirxCore
import AppKit
import CryptoKit
import PirxSession
import Security
import SwiftUI

// ---------------------------------------------------------------------------
// Updater — nowa wersja z wydań na GitHubie
//
// Pyta raz na dobę o najnowsze wydanie i niczego o tym Macu nie mówi. Pobraną
// aplikację przyjmuje tylko z tym samym podpisem, jaki ma ona sama: kto przejmie
// konto z wydaniami, nie podmieni programu bez klucza. Dlatego też zgody macOS
// zostają po aktualizacji.
// ---------------------------------------------------------------------------

struct Release: Equatable, Sendable {
    var version: String
    var notes: String
    var archive: URL
    var page: URL
    /// Suma SHA-256 z opisu pliku na GitHubie, gdy jest.
    var digest: String?

    /// Wydanie z odpowiedzi GitHuba; nil, gdy nie ma w nim archiwum aplikacji.
    init?(_ data: Data) {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let tag = json["tag_name"] as? String, json["draft"] as? Bool != true, json["prerelease"] as? Bool != true,
            let page = (json["html_url"] as? String).flatMap(URL.init), let files = json["assets"] as? [[String: Any]],
            let file = files.first(where: { ($0["name"] as? String)?.hasSuffix(".zip") == true }), let archive = (file["browser_download_url"] as? String).flatMap(URL.init), archive.scheme == "https" || Updater.trial != nil
        else { return nil }
        version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        (notes, self.archive, self.page) = (json["body"] as? String ?? "", archive, page)
        digest = (file["digest"] as? String).flatMap { $0.hasPrefix("sha256:") ? String($0.dropFirst(7)).lowercased() : nil }
    }

    /// „1.10” jest nowsze niż „1.9”.
    static func isNewer(_ one: String, than other: String) -> Bool { one.compare(other, options: .numeric) == .orderedDescending }
}

@MainActor
final class Updater: ObservableObject {
    var hasNew: Bool {
        switch state { case .available, .ready, .loading: true; default: false }
    }
    enum State: Equatable { case idle, checking, current, available(Release), loading(Double), ready(Release), failed(String) }
    static let shared = Updater()
    static let repository = "marcinkowskimikolaj/pirx"
    /// Próba aktualizacji przed wydaniem: adres udawanego wydania, tylko przy osobnym folderze danych. Podpis sprawdzamy tak samo.
    nonisolated static let trial = ProcessInfo.processInfo.environment["PIRX_DANE"] == nil ? nil : ProcessInfo.processInfo.environment["PIRX_WYDANIE"].flatMap(URL.init)

    @Published private(set) var state = State.idle
    private(set) var checkedAt = UserDefaults.standard.object(forKey: "pirx.updateChecked") as? Date
    var isAutomatic: Bool {
        get { UserDefaults.standard.object(forKey: "pirx.updates") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "pirx.updates") }
    }
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    private var prepared: URL?

    /// Kto zbudował Pirxa sam, aktualizuje go z kodu: wydanie ma inny podpis.
    var isOfficial: Bool { Self.requirement(of: Bundle.main.bundleURL)?.contains(Self.officialLeaf) == true }
    private static let officialLeaf = "86655caf9c4103abb75336fc083f84a184ada593"

    /// Raz na dobę, gdy człowiek tego nie wyłączył.
    func checkDaily() {
        guard isAutomatic, isOfficial, checkedAt.map({ Date().timeIntervalSince($0) > 86400 }) ?? true else { return }
        switch state {
        case .idle, .current, .failed: break
        default: return
        }
        // Bez internetu ponawia co kwadrans.
        guard Date().timeIntervalSince(triedAt) > 900 else { return }
        triedAt = Date()
        check()
    }
    private var triedAt = Date.distantPast

    func check() {
        guard ![.checking].contains(state), !isBusy else { return }
        state = .checking
        Task {
            var request = URLRequest(url: Self.trial ?? URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest")!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("Pirx", forHTTPHeaderField: "User-Agent")
            guard let (data, answer) = try? await URLSession.shared.data(for: request) else { return state = .failed(L("Nie udało się połączyć z GitHubem.")) }
            let code = (answer as? HTTPURLResponse)?.statusCode
            // 404: nie ma jeszcze żadnego wydania.
            guard code == 200 || code == 404 else { return state = .failed(L("GitHub chwilowo nie odpowiada. Spróbuj później.")) }
            checkedAt = Date()
            UserDefaults.standard.set(checkedAt, forKey: "pirx.updateChecked")
            guard code == 200, let release = Release(data) else { return state = .current }
            state = Release.isNewer(release.version, than: version) ? .available(release) : .current
        }
    }

    private var isBusy: Bool { if case .loading = state { true } else { false } }

    /// Pobierz i sprawdź; podmiana dopiero po kliknięciu.
    func download(_ release: Release) {
        guard !isBusy else { return }
        state = .loading(0)
        Task {
            do {
                prepared = try await Self.prepare(release) { part in Task { @MainActor in if self.isBusy { self.state = .loading(part) } } }
                state = .ready(release)
            } catch { state = .failed((error as? Problem)?.text ?? L("Nie udało się pobrać aktualizacji.")) }
        }
    }

    struct Problem: Error { var text: String }

    private static func prepare(_ release: Release, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pirx-aktualizacja-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let watcher = Progress(progress), (file, answer) = try await URLSession.shared.download(from: release.archive, delegate: watcher)
        guard (answer as? HTTPURLResponse)?.statusCode == 200 else { throw Problem(text: L("GitHub nie oddał pliku aktualizacji.")) }
        let archive = folder.appendingPathComponent("Pirx.zip")
        try FileManager.default.moveItem(at: file, to: archive)
        if let digest = release.digest {
            let sum = SHA256.hash(data: try Data(contentsOf: archive, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
            guard sum == digest else { throw Problem(text: L("Pobrany plik jest uszkodzony. Spróbuj jeszcze raz.")) }
        }
        let unpack = Process()
        (unpack.executableURL, unpack.arguments) = (URL(fileURLWithPath: "/usr/bin/ditto"), ["-x", "-k", archive.path, folder.path])
        try unpack.run()
        unpack.waitUntilExit()
        let app = folder.appendingPathComponent("Pirx.app")
        guard unpack.terminationStatus == 0, FileManager.default.fileExists(atPath: app.path) else { throw Problem(text: L("W archiwum nie ma aplikacji.")) }
        try verify(app, version: release.version)
        return app
    }

    /// Ten sam podpis i nie starsza wersja: inaczej ktoś mógłby podsunąć dawną, z naprawioną już dziurą.
    nonisolated static func verify(_ app: URL, version: String, against own: URL = Bundle.main.bundleURL) throws {
        guard let wanted = requirement(of: own) else { throw Problem(text: L("Ta kopia Pirxa nie ma podpisu, więc nie da się sprawdzić nowej.")) }
        var code: SecStaticCode?, rule: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code, SecRequirementCreateWithString(wanted as CFString, [], &rule) == errSecSuccess, let rule,
            SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode), rule) == errSecSuccess
        else { throw Problem(text: L("Podpis nowej wersji się nie zgadza, więc jej nie instaluję.")) }
        let inside = Bundle(url: app)?.infoDictionary?["CFBundleShortVersionString"] as? String
        guard inside == version else { throw Problem(text: L("Nowa wersja nie jest tym, co zapowiada wydanie.")) }
    }

    /// „identifier "…" and certificate leaf = H"…"”
    nonisolated static func requirement(of app: URL) -> String? {
        var code: SecStaticCode?, rule: SecRequirement?, text: CFString?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code, SecCodeCopyDesignatedRequirement(code, [], &rule) == errSecSuccess, let rule,
            SecRequirementCopyString(rule, [], &text) == errSecSuccess, let text, (text as String).contains("certificate") else { return nil }
        return text as String
    }

    /// Podmień i uruchom ponownie. Stara wersja leży w Koszu, na wypadek gdyby nowa się nie podobała.
    func install() {
        guard case .ready = state, let prepared else { return }
        let here = Bundle.main.bundleURL
        do {
            try Self.verify(prepared, version: Bundle(url: prepared)?.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            let next = here.deletingLastPathComponent().appendingPathComponent(".Pirx-nowy.app")
            try? FileManager.default.removeItem(at: next)
            try FileManager.default.copyItem(at: prepared, to: next)
            var trashed: NSURL?
            try FileManager.default.trashItem(at: here, resultingItemURL: &trashed)
            do { try FileManager.default.moveItem(at: next, to: here) } catch {
                // Bez aplikacji nikogo nie zostawiamy.
                if let trashed { try? FileManager.default.moveItem(at: trashed as URL, to: here) }
                throw error
            }
            try? FileManager.default.removeItem(at: prepared.deletingLastPathComponent())
            relaunch(here)
        } catch { state = .failed((error as? Problem)?.text ?? L("Nie udało się podmienić aplikacji. Przeciągnij Pirxa do folderu Aplikacje i spróbuj ponownie.")) }
    }

    private func relaunch(_ app: URL) {
        let wait = Process()
        // Czeka, aż ta kopia zniknie, i otwiera nową.
        (wait.executableURL, wait.arguments) = (URL(fileURLWithPath: "/bin/sh"), ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open \"$2\"", "pirx", "\(ProcessInfo.processInfo.processIdentifier)", app.path])
        try? wait.run()
        NSApp.terminate(nil)
    }

    private final class Progress: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
        let tell: @Sendable (Double) -> Void
        init(_ tell: @escaping @Sendable (Double) -> Void) { self.tell = tell }
        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData: Int64, totalBytesWritten done: Int64, totalBytesExpectedToWrite all: Int64) {
            if all > 0 { tell(Double(done) / Double(all)) }
        }
        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
    }
}

/// Karta z wersją i aktualizacją w Konfiguracji.
struct UpdateCard: View {
    @ObservedObject var updater = Updater.shared

    var body: some View {
        Card(title: updater.isOfficial ? "Pirx \(updater.version)" : L("Pirx z kodu"), detail: detail, trailing: { action }) {
            if case .loading(let part) = updater.state { ProgressView(value: part).tint(Look.primary).padding(.horizontal, 20).padding(.bottom, 12) }
            if case .available(let release) = updater.state, !release.notes.isEmpty {
                Text(release.notes.prefix(600)).font(Look.sans(12)).foregroundStyle(Look.muted).padding(.horizontal, 20).padding(.bottom, 12).fixedSize(horizontal: false, vertical: true)
            }
            if updater.isOfficial {
                Row(name: L("Sprawdza raz na dobę"), detail: L("Pyta GitHuba o najnowsze wydanie. Niczego o Tobie nie wysyła"), isFirst: true) {
                    Toggle(L("Sprawdza raz na dobę"), isOn: Binding { updater.isAutomatic } set: { updater.isAutomatic = $0; updater.objectWillChange.send() }).toggleStyle(PirxSwitch())
                }
            }
        }
    }

    private var detail: String {
        guard updater.isOfficial else { return L("Wersja zbudowana z kodu. Nową pobierzesz, budując ją ponownie") }
        return switch updater.state {
        case .idle: updater.checkedAt.map { L("Sprawdzono \($0.formatted(.relative(presentation: .named).locale(AppLanguage.current.locale)))") } ?? L("Jeszcze nie sprawdzano")
        case .checking: L("Sprawdzam")
        case .current: L("Masz najnowszą wersję")
        case .available(let release): L("Jest nowa wersja \(release.version)")
        case .loading: L("Pobieram")
        case .ready(let release): L("Wersja \(release.version) jest pobrana i sprawdzona. Zgody i ustawienia zostają")
        case .failed(let why): why
        }
    }

    @ViewBuilder private var action: some View {
        if updater.isOfficial {
            switch updater.state {
            case .available(let release): Button(L("Pobierz")) { updater.download(release) }.buttonStyle(.pirxMain)
            case .ready: Button(L("Zainstaluj i uruchom ponownie")) { updater.install() }.buttonStyle(.pirxMain)
            case .checking, .loading: ProgressView().controlSize(.small)
            default: Button(L("Sprawdź")) { updater.check() }.buttonStyle(.pirx)
            }
        }
    }
}
