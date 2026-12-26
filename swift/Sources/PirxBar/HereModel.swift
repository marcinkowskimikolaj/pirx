import CryptoKit
import Foundation
import PirxCore

/// Model Pirxa na tym Macu: Gemma 4 E2B dostrojona do sterowania komputerem, na Neural Engine.
/// Zrobił ją Kamil Pyć w projekcie Skyfall (Apache 2.0).
enum HereModel {
    static let url = URL(string: "https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai/resolve/8d9ce5cb45c29009c2b47b0e5e83878f56d0c901/gemma-4-E2B-skyfall_coreai_4k.litertlm")!
    static let sha256 = "e843e31a6697bad728db5e8125efcf5c9b0e9a34a44e49db49f82829293d9232", bytes: Int64 = 3_193_123_456
    static var file: URL { PirxCore.modelRoot().appendingPathComponent(PirxCore.LITERT_MODEL_FILENAME) }
    static var isInstalled: Bool { FileManager.default.fileExists(atPath: file.path) }
    /// Neural Engine przyjmuje ten model dopiero od macOS 27.
    static var fits: Bool { ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)) }
}

/// Pobieranie i usuwanie modelu. Przerwane idzie dalej od miejsca, w którym stanęło.
@MainActor
final class HereStore: NSObject, ObservableObject {
    static let shared = HereStore()
    enum Stage: Equatable { case idle, downloading(Double), checking, failed(String) }
    @Published private(set) var stage = Stage.idle
    /// Model jest gotowy do użycia.
    var ready: () -> Void = {}
    private var task: URLSessionDownloadTask?
    private var rest: URL { HereModel.file.deletingLastPathComponent().appendingPathComponent("pobieranie.dalej") }
    private lazy var session = URLSession(configuration: .default, delegate: Receiver(), delegateQueue: nil)

    func download() {
        guard task == nil else { return }
        let folder = HereModel.file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Plik i jego kopia w trakcie przenoszenia.
        let free = (try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? .max
        guard free > HereModel.bytes + 2_000_000_000 else { return stage = .failed(L("Potrzeba ok. 5 GB wolnego miejsca na dysku")) }
        stage = .downloading(0)
        let new = (try? Data(contentsOf: rest)).map { session.downloadTask(withResumeData: $0) } ?? session.downloadTask(with: HereModel.url)
        try? FileManager.default.removeItem(at: rest)
        task = new
        new.resume()
    }

    func cancel() {
        let rest = rest
        task?.cancel { data in try? data?.write(to: rest) }
        (task, stage) = (nil, .idle)
    }

    func delete() {
        try? FileManager.default.removeItem(at: HereModel.file)
        try? FileManager.default.removeItem(at: HereModel.file.deletingLastPathComponent().appendingPathComponent("litert-cache"))
        objectWillChange.send()
    }

    fileprivate func got(_ part: Double) { if task != nil { stage = .downloading(part) } }

    fileprivate func finished(_ file: URL?, _ error: (any Error)?) {
        guard task != nil else {
            // Stopped in the very moment it ended.
            if let file { try? FileManager.default.removeItem(at: file) }
            return
        }
        task = nil
        guard let file else {
            if let data = (error as? URLError)?.downloadTaskResumeData { try? data.write(to: rest) }
            return stage = .failed(L("Nie udało się pobrać. Sprawdź internet i miejsce na dysku."))
        }
        stage = .checking
        Task {
            let isRight = await Task.detached { Self.sum(of: file) == HereModel.sha256 }.value
            if isRight, (try? FileManager.default.moveItem(at: file, to: HereModel.file)) != nil {
                stage = .idle
                ready()
            } else {
                try? FileManager.default.removeItem(at: file)
                stage = .failed(L("Pobrany plik jest uszkodzony. Spróbuj jeszcze raz."))
            }
        }
    }

    nonisolated private static func sum(of file: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        var hash = SHA256()
        while autoreleasepool(invoking: { () -> Bool in
            guard let part = try? handle.read(upToCount: 8 << 20), !part.isEmpty else { return false }
            hash.update(data: part)
            return true
        }) {}
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private final class Receiver: NSObject, URLSessionDownloadDelegate, Sendable {
        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData: Int64, totalBytesWritten done: Int64, totalBytesExpectedToWrite all: Int64) {
            Task { @MainActor in HereStore.shared.got(Double(done) / Double(HereModel.bytes)) }
        }

        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
            // Plik znika, gdy ta funkcja wraca.
            let kept = HereModel.file.deletingLastPathComponent().appendingPathComponent("pobrany-\(UUID().uuidString.prefix(8))")
            let isThere = (downloadTask.response as? HTTPURLResponse).map { [200, 206].contains($0.statusCode) } == true && (try? FileManager.default.moveItem(at: location, to: kept)) != nil
            Task { @MainActor in HereStore.shared.finished(isThere ? kept : nil, nil) }
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
            guard let error, (error as? URLError)?.code != .cancelled else { return }
            Task { @MainActor in HereStore.shared.finished(nil, error) }
        }
    }
}
