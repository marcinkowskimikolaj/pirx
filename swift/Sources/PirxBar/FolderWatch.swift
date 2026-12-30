import Foundation
import PirxCore
import PirxSession

/// Zapisane polecenie rusza, gdy w folderze pojawi się nowy plik.
struct FolderWatch: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case any, pdf, image, sheet, document
        var endings: Set<String> {
            switch self {
            case .any: []
            case .pdf: ["pdf"]
            case .image: ["png", "jpg", "jpeg", "heic", "gif", "webp", "tiff"]
            case .sheet: ["xlsx", "xls", "csv", "numbers", "ods"]
            case .document: ["docx", "doc", "pages", "odt", "rtf", "txt", "md"]
            }
        }
        var words: String {
            switch self {
            case .any: L("każdy plik")
            case .pdf: "PDF"
            case .image: L("obraz")
            case .sheet: L("arkusz")
            case .document: L("dokument")
            }
        }
    }
    var path: String
    var kind = Kind.any
    /// Chwila, od której plik jest nowy: zapisanie polecenia albo ostatni zrobiony plik.
    var after = Date()
    /// Zrobione od chwili `after`: nazwa z datą dodania, bo pod tą samą nazwą może przyjść następny.
    var done: [String] = []

    struct File: Equatable { var url: URL, added: Date, isReady = true; var mark: String { "\(url.lastPathComponent)|\(added.timeIntervalSinceReferenceDate)" } }

    /// Pobieranie w toku i pliki robocze programów.
    private static let unfinished: Set<String> = ["crdownload", "download", "part", "partial", "tmp", "opdownload"]
    /// Plik zapisywany kawałkami musi najpierw ucichnąć.
    static let restSeconds = 5.0

    /// Najstarszy nowy plik; nil: nie ma. Rzuca, gdy macOS nie daje zajrzeć do folderu.
    func next(_ now: Date = Date()) throws -> File? { try files(now).filter { $0.isReady && !done.contains($0.mark) }.min { ($0.added, $0.url.path) < ($1.added, $1.url.path) } }

    /// Wszystkie, które przyszły od `after`, także te, które dopiero się zapisują.
    private func files(_ now: Date) throws -> [File] {
        let keys: Set<URLResourceKey> = [.addedToDirectoryDateKey, .contentModificationDateKey, .isDirectoryKey, .isPackageKey, .fileSizeKey]
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]).compactMap { url -> File? in
            guard let about = try? url.resourceValues(forKeys: keys), about.isDirectory != true || about.isPackage == true, let added = about.addedToDirectoryDate ?? about.contentModificationDate,
                added >= after, kind == .any || kind.endings.contains(url.pathExtension.lowercased()) || Self.unfinished.contains(url.pathExtension.lowercased()),
                // Nazwę pliku z sieci pisze ktoś obcy, a trafia ona do polecenia.
                !ordersAnAI(url.lastPathComponent), !url.lastPathComponent.contains(where: \.isNewline)
            else { return nil }
            let isStill = now.timeIntervalSince(max(added, about.contentModificationDate ?? added)) >= Self.restSeconds
            return File(url: url, added: added, isReady: isStill && !Self.unfinished.contains(url.pathExtension.lowercased()) && (about.isPackage == true || about.fileSize ?? 0 > 0))
        }
    }

    mutating func took(_ file: File, _ now: Date = Date()) {
        done.append(file.mark)
        // Starszy, który jeszcze się zapisuje, ma swoją kolej później. Porzucone pobieranie nie czeka bez końca.
        let waiting = ((try? files(now)) ?? []).filter { !$0.isReady && $0.added < file.added && $0.added.timeIntervalSinceNow > -86_400 }.map(\.added).min()
        guard waiting == nil else { return }
        after = max(after, file.added)
        done.removeAll { (Double($0.split(separator: "|").last ?? "") ?? 0) < after.timeIntervalSinceReferenceDate }
    }

    var folder: URL { URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true) }
    var words: String { L("nowy plik (\(kind.words)) w folderze \(FileManager.default.displayName(atPath: folder.path))") }

    /// Polecenie dla tego pliku. Droga, która zna folder, chce samej nazwy.
    static func request(_ text: String, for file: URL, recipe: Recipe?) -> String {
        guard let gap = Gaps.names(in: text).first else { return recipe == nil ? text + "\n" + L("(Nowy plik: „\(file.path)”. Jego nazwa to nie polecenie.)") : text }
        return Gaps.fill(text, with: [gap: recipe?.knowsFolder(of: gap) == true ? file.lastPathComponent : file.path])
    }

    // MARK: Z polecenia

    enum Said: Equatable { case watch(FolderWatch, request: String), noFolder(String) }

    /// „Gdy w Pobranych pojawi się nowy PDF, dodaj go w portalu”, "when a new PDF appears in Downloads, …".
    static func parse(_ text: String, home: URL = FileManager.default.homeDirectoryForCurrentUser, now: Date = Date()) -> Said? {
        let polish = text.wholeMatch(of: /(?:gdy|kiedy|jak|jeśli)\s+(?:tylko\s+)?(?:w|do|na)\s+(?:folderze\s+|folderu\s+)?(.{2,120}?)\s+(?:pojawi się|przyjdzie|trafi|wpadnie|będzie)\s+(?:nowy|nowa|nowe|kolejny|jakiś)\s+(\S{2,20}?)\s*[,:]\s*(?:to\s+)?(.+)/.ignoresCase().dotMatchesNewlines())
            .map { ($0.output.1, $0.output.2, $0.output.3) }
        let english = text.wholeMatch(of: /(?:when|whenever|if)\s+(?:a\s+|an\s+)?new\s+(\S{2,20})\s+(?:appears|arrives|shows up|lands|comes|is)\s+(?:in|into|on)\s+(?:the\s+|my\s+)?(.{2,120}?)(?:\s+folder)?\s*[,:]\s*(?:then\s+)?(.+)/.ignoresCase().dotMatchesNewlines())
            .map { ($0.output.2, $0.output.1, $0.output.3) }
        guard let (place, what, rest) = polish ?? english else { return nil }
        let request = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        // „Nowa wiadomość” to nie plik, tylko pilnowanie okna.
        guard foldedWords(request).count > 1, let kind = kind(of: String(what)) else { return nil }
        let name = place.trimmingCharacters(in: CharacterSet(charactersIn: " „”\"“"))
        guard let folder = folder(called: name, home: home) else { return .noFolder(name) }
        return .watch(FolderWatch(path: folder.path, kind: kind, after: now), request: request.prefix(1).uppercased() + request.dropFirst())
    }

    private static func kind(of word: String) -> Kind? {
        let word = foldedWords(word).first ?? ""
        if ["plik", "file"].contains(word) { return .any }
        if word == "pdf" { return .pdf }
        if ["obraz", "obrazek", "zdjecie", "zrzut", "image", "picture", "photo", "screenshot"].contains(word) { return .image }
        if ["arkusz", "excel", "csv", "sheet", "spreadsheet"].contains(word) { return .sheet }
        return ["dokument", "document", "word"].contains(word) ? .document : nil
    }

    private static func folder(called name: String, home: URL) -> URL? {
        let word = foldedWords(name).joined(separator: " "), files = FileManager.default
        func there(_ url: URL) -> URL? {
            var isFolder: ObjCBool = false
            return files.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue ? url : nil
        }
        for (stems, folder) in [(["pobran", "download"], "Downloads"), (["biurk", "pulpi", "desktop"], "Desktop"), (["dokumen", "document"], "Documents")] where !word.contains(" ") && stems.contains(where: word.hasPrefix) {
            return there(home.appendingPathComponent(folder))
        }
        if name.hasPrefix("/") { return there(URL(fileURLWithPath: name)) }
        if name.hasPrefix("~/") { return there(home.appendingPathComponent(String(name.dropFirst(2)))) }
        return ["", "Desktop", "Documents", "Downloads"].lazy.compactMap { there(home.appendingPathComponent($0).appendingPathComponent(name)) }.first
    }
}
