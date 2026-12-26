import CoreGraphics
import CoreText
import Foundation
import ImageIO
import os
import Vision

// ---------------------------------------------------------------------------
// ScreenText — controls whose words are on screen but not in the tree
//
// The vision model finds anything, in about a second. Many controls it is
// asked for carry their name as plain text, and reading that takes a tenth of
// it. Only one line that says exactly what was asked for counts: a word in
// the middle of a paragraph is no button. Everything else stays with the model.
// ---------------------------------------------------------------------------

/// One line of text on an image; `frame` runs from 0 to 1, from the top left.
public struct ScreenLine: Sendable, Equatable {
    public var text: String
    public var frame: CGRect

    public init(text: String, frame: CGRect) {
        self.text = text
        self.frame = frame
    }
}

/// Runs work that may take far too long, one at a time. Work that was given up
/// on goes on, and until it ends nothing else is started.
final class ImpatientRunner: @unchecked Sendable {
    private let lock = NSLock()
    private var busy = false

    /// The result, or nil when it takes longer than `limitMs`.
    func run<T: Sendable>(limitMs: Int, _ work: @escaping @Sendable () -> T) -> T? {
        lock.lock()
        let wasBusy = busy
        busy = true
        lock.unlock()
        if wasBusy { return nil }
        let box = ResultBox<T>()
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            box.value = work()
            lock.lock()
            busy = false
            lock.unlock()
            done.signal()
        }
        return done.wait(timeout: .now() + .milliseconds(limitMs)) == .success ? box.value : nil
    }
}

private final class ResultBox<T>: @unchecked Sendable {
    var value: T?
}

private let textReader = ImpatientRunner(), quickReader = ImpatientRunner()

/// The exact reader needs a model that macOS prepares once for every new build of a program: mostly in seconds, but
/// for hours when that service is busy, and until then every reader in the same process waits with it. So another
/// process asks for it, and the quick reader works meanwhile.
public enum TextModel {
    /// Pirx itself, started again with `argument`. Without it (tests) the model counts as ready.
    nonisolated(unsafe) public static var helper: URL?
    /// Remembers here for which build it is ready.
    nonisolated(unsafe) public static var folder = FileManager.default.temporaryDirectory
    public static let argument = "--napisy"
    private static let state = OSAllocatedUnfairLock(initialState: (isReady: false, isAsked: false))
    private static var mark: URL { folder.appendingPathComponent("napisy") }
    private static var build: String { (helper.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }?.timeIntervalSince1970).map { "\($0)" } ?? "" }

    static var isReady: Bool {
        guard helper != nil else { return true }
        if state.withLock({ $0.isReady }) { return true }
        guard (try? String(contentsOf: mark, encoding: .utf8)) == build else { return false }
        state.withLock { $0.isReady = true }
        return true
    }

    /// Ask for it, once in this process.
    public static func prepare() {
        guard let helper, !isReady, state.withLock({ let was = $0.isAsked; $0.isAsked = true; return !was }) else { return }
        let process = Process()
        process.executableURL = helper
        process.arguments = [argument]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.qualityOfService = .utility
        process.terminationHandler = { process in
            guard process.terminationStatus == 0 else { return }
            try? build.write(to: mark, atomically: true, encoding: .utf8)
            state.withLock { $0.isReady = true }
        }
        try? process.run()
    }

    /// What that process does: read one word the exact way. It goes when Pirx does.
    public static func prepareHere() -> Never {
        let parent = getppid()
        Thread.detachNewThread { while getppid() == parent { sleep(2) }; exit(1) }
        let context = CGContext(data: nil, width: 160, height: 40, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)
        context?.setFillColor(gray: 1, alpha: 1)
        context?.fill(CGRect(x: 0, y: 0, width: 160, height: 40))
        context?.textPosition = CGPoint(x: 10, y: 12)
        context.map { CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: "Pirx", attributes: [.init(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 20, nil)])), $0) }
        guard let image = context?.makeImage() else { exit(1) }
        exit(recognizeLines(image).isEmpty ? 1 : 0)
    }
}

/// The exact way when it is ready and answers in time, or else the quick one, which mixes up a Polish letter now and then.
private func read(limitMs: Int, _ image: @escaping @Sendable () -> CGImage?) -> [ScreenLine] {
    if TextModel.isReady { if let lines = textReader.run(limitMs: limitMs, { image().map { recognizeLines($0) } ?? [] }) { return lines } } else { TextModel.prepare() }
    return quickReader.run(limitMs: 1000) { image().map { recognizeLines($0, isQuick: true) } ?? [] } ?? []
}

/// Every line of text on the image; empty when it cannot be read in time. That
/// takes some 50 ms, but macOS prepares its text model on the very first use,
/// for as long as 25 s. The vision model answers meanwhile.
public func readScreenText(_ path: URL, limitMs: Int = 400) -> [ScreenLine] {
    // Loaded here: the caller may delete the file as soon as this returns.
    guard let data = try? Data(contentsOf: path) else { return [] }
    return read(limitMs: limitMs) { image(from: data) }
}

private func image(from data: Data) -> CGImage? {
    CGImageSourceCreateWithData(data as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
}

/// The same for a picture in memory, off the caller's thread.
public func readPictureText(_ picture: Data, limitMs: Int = 1500) async -> [ScreenLine] {
    await withCheckedContinuation { done in
        DispatchQueue.global(qos: .userInitiated).async {
            done.resume(returning: read(limitMs: limitMs) { image(from: picture) })
        }
    }
}

/// The same with more patience.
public func readWholePictureText(_ picture: Data) async -> [ScreenLine] {
    await withCheckedContinuation { done in
        DispatchQueue.global(qos: .userInitiated).async {
            TextModel.prepare()
            // A person waits for these words: a few seconds more are worth the right letters.
            let until = Date().addingTimeInterval(8)
            while !TextModel.isReady, Date() < until { usleep(100_000) }
            done.resume(returning: read(limitMs: 8000) { image(from: picture) })
        }
    }
}

/// Every line in one part of a display, `area` from 0 to 1, with frames on the
/// whole of it. The model's picture of a large display is too small to read;
/// this part is taken again in full size. nil when it cannot be.
func readScreenText(on display: DisplayGeometry, area: CGRect, limitMs: Int = 600) -> [ScreenLine]? {
    let part = area.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    guard !part.isEmpty, let image = screenImage(display, maxWidth: SCREEN_TEXT_MAX_WIDTH, area: CGRect(
        x: part.minX * display.width, y: part.minY * display.height,
        width: part.width * display.width, height: part.height * display.height
    )) else { return nil }
    return read(limitMs: limitMs) { image }.map { placed($0, in: part) }
}

/// A line read from one part of an image, where it is on the whole of it.
func placed(_ line: ScreenLine, in part: CGRect) -> ScreenLine {
    ScreenLine(text: line.text, frame: CGRect(
        x: part.minX + line.frame.minX * part.width, y: part.minY + line.frame.minY * part.height,
        width: line.frame.width * part.width, height: line.frame.height * part.height
    ))
}

/// Enough for a window that fills a Retina display.
let SCREEN_TEXT_MAX_WIDTH: UInt32 = 2880

private func recognizeLines(_ image: CGImage, isQuick: Bool = false) -> [ScreenLine] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = isQuick ? .fast : .accurate
    // Names of controls are not sentences: a "corrected" one is another one.
    request.usesLanguageCorrection = false
    let supported = (try? request.supportedRecognitionLanguages()) ?? []
    let preferred = Locale.preferredLanguages.compactMap { language in
        supported.first { $0 == language } ?? supported.first { $0.prefix(2) == language.prefix(2) }
    }
    request.recognitionLanguages = preferred.contains("en-US") ? preferred : preferred + ["en-US"]
    try? VNImageRequestHandler(cgImage: image).perform([request])
    return (request.results ?? []).compactMap { line in
        guard let text = line.topCandidates(1).first?.string else { return nil }
        let box = line.boundingBox
        return ScreenLine(
            text: text, frame: CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
        )
    }
}

/// The one line that says `phrase` and nothing else, inside `area` when given
/// (0 to 1, like the lines). nil when there is none, or more than one.
public func lineSaying(_ phrase: String, in lines: [ScreenLine], area: CGRect? = nil) -> ScreenLine? {
    let wanted = words(phrase)
    guard wanted.joined().count > 1 else { return nil }
    let matches = lines.filter { line in
        guard area.map({ $0.contains(CGPoint(x: line.frame.midX, y: line.frame.midY)) }) ?? true else { return false }
        return words(line.text) == wanted
    }
    return matches.count == 1 ? matches[0] : nil
}

/// The line the model picks for `task` out of the text on the screen, as it
/// picks a control out of the tree; nil when it finds none it is sure of, or
/// when the same words are on the screen twice.
func pickedLine(
    _ task: String, in lines: [ScreenLine], area: CGRect? = nil, model: any Model, threshold: Double
) throws -> ScreenLine? {
    let taskWords = Set(words(task))
    let inside = lines.filter { line in
        guard area.map({ $0.contains(CGPoint(x: line.frame.midX, y: line.frame.midY)) }) ?? true else { return false }
        // A sentence is no control, and one letter is mostly a misread icon.
        return line.text.count > 1 && line.text.count <= 60
    }
    let ranked = inside.enumerated()
        .map { (order: $0.offset, line: $0.element, score: labelScore($0.element.text, taskWords: taskWords)) }
        .sorted { ($0.score, $1.order) > ($1.score, $0.order) }
        .prefix(SCREEN_TEXT_LINES).sorted { $0.order < $1.order }.map(\.line)
    guard !ranked.isEmpty else { return nil }
    let elements = ranked.map { ModelElement(role: "AXButton", label: $0.text) }
    let decision = try model.decide(elements, task: task, shortlist: nil)
    guard let index = decision.index, index < ranked.count, decision.p >= threshold else { return nil }
    let picked = ranked[index]
    // The second look large screens get too: the best of a bad list is no target.
    guard let verified = try? model.verify(label: picked.text, role: "AXButton", task: task), verified.pYes >= 0.5
    else { return nil }
    return inside.filter { words($0.text) == words(picked.text) }.count == 1 ? picked : nil
}

/// As many as the decide prompt can address.
let SCREEN_TEXT_LINES = 51
