import AppKit
import CoreGraphics
import Foundation
import os
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

// ---------------------------------------------------------------------------
// Screen capture, display geometry, and 0-1000 grid -> points conversion.
// Captured in this process: starting `screencapture` and `sips` for it took
// about half a second per request.
// ---------------------------------------------------------------------------

let screencapturePath = "/usr/sbin/screencapture"

/// Convert a model grounding point (0-1000 grid, y first) to screen points
/// local to the captured display. Add the display origin for global points.
public func gridToPoints(y: Int64, x: Int64, width: Double, height: Double) -> (x: Double, y: Double) {
    (Double(x) / 1000.0 * width, Double(y) / 1000.0 * height)
}

/// Main display size in points (CoreGraphics `CGDisplayBounds(CGMainDisplayID())`).
public func mainDisplayPoints() throws -> (Double, Double) {
    let bounds = CGDisplayBounds(CGMainDisplayID())
    guard bounds.size.width > 0.0, bounds.size.height > 0.0 else {
        throw PirxError("CoreGraphics reported a zero-sized main display")
    }
    return (bounds.size.width, bounds.size.height)
}

/// Size of `display` in points.
public func displayPoints(_ display: DisplayGeometry) throws -> (Double, Double) {
    guard display.width > 0.0, display.height > 0.0 else {
        throw PirxError("CoreGraphics reported a zero-sized display")
    }
    return (display.width, display.height)
}

/// Pixel size of an image file.
public func imagePixelSize(_ path: URL) throws -> (Double, Double) {
    guard let source = CGImageSourceCreateWithURL(path as CFURL, nil),
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
        let width = properties[kCGImagePropertyPixelWidth] as? Double,
        let height = properties[kCGImagePropertyPixelHeight] as? Double
    else { throw PirxError("no pixel size in \(path.path)") }
    return (width, height)
}

private func temporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("pirx-screen-\(UUID().uuidString.prefix(8))")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
}

/// Hands a completion handler's result to the thread waiting for it.
private final class CaptureBox: @unchecked Sendable {
    private let lock = NSLock()
    private let done = DispatchSemaphore(value: 0)
    private var image: CGImage?

    func finish(_ image: CGImage?) {
        lock.withLock { self.image = image }
        done.signal()
    }

    func wait(seconds: Double) -> CGImage? {
        _ = done.wait(timeout: .now() + seconds)
        return lock.withLock { image }
    }
}

/// The display at up to `maxWidth` pixels, without Pirx's own windows; nil
/// when ScreenCaptureKit refuses or does not answer in time. With `area`, only
/// that part of the display, in points from its top left.
func screenImage(_ display: DisplayGeometry, maxWidth: UInt32, area: CGRect? = nil) -> CGImage? {
    let size = area?.size ?? CGSize(width: display.width, height: display.height)
    let box = CaptureBox()
    SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { content, _ in
        guard let content, let target = content.displays.first(where: { $0.displayID == display.id }) else {
            return box.finish(nil)
        }
        let own = content.applications.filter { $0.processID == getpid() }
        let filter = SCContentFilter(display: target, excludingApplications: own, exceptingWindows: [])
        let native = size.width * Double(filter.pointPixelScale)
        let width = min(Double(maxWidth), native)
        let configuration = SCStreamConfiguration()
        configuration.width = Int(width)
        configuration.height = Int((width * size.height / size.width).rounded())
        if let area { configuration.sourceRect = area }
        configuration.showsCursor = false
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) { image, _ in
            box.finish(image)
        }
    }
    return box.wait(seconds: 3)
}

/// The display by way of `screencapture`, for when ScreenCaptureKit fails.
private func screenImageFromTool(_ display: DisplayGeometry, maxWidth: UInt32, directory: URL) throws -> CGImage {
    let path = directory.appendingPathComponent("full.jpg")
    defer { try? FileManager.default.removeItem(at: path) }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: screencapturePath)
    process.arguments = ["-x", "-t", "jpg", "-D", String(display.captureIndex), path.path]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0, let source = CGImageSourceCreateWithURL(path as CFURL, nil) else {
        throw PirxError("macOS screen capture failed; check Screen Recording permission")
    }
    let (width, height) = try imagePixelSize(path)
    let scale = min(1, Double(maxWidth) / width)
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: max(width, height) * scale,
    ] as CFDictionary) else { throw PirxError("could not read the screen capture") }
    return image
}

/// Capture the target display as JPEG, at most `maxWidth` pixels wide.
/// Returns the image path and the temporary directory keeping it alive.
/// `display` defaults to the screen that owns the front window.
public func captureJPEG(
    maxWidth: UInt32, tempDir: URL? = nil, display: DisplayGeometry? = nil
) throws -> (path: URL, dir: URL) {
    let directory = try tempDir ?? temporaryDirectory()
    let path = directory.appendingPathComponent("screen.jpg")
    let target = display ?? targetDisplay(
        pid: NSWorkspace.shared.frontmostApplication?.processIdentifier
    )
    let image = try screenImage(target, maxWidth: maxWidth)
        ?? screenImageFromTool(target, maxWidth: maxWidth, directory: directory)
    guard let file = CGImageDestinationCreateWithURL(path as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { throw PirxError("could not write the screen capture") }
    CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
    guard CGImageDestinationFinalize(file) else { throw PirxError("could not write the screen capture") }
    return (path, directory)
}

/// The front window of `pid` as a JPEG up to `maxWidth` pixels wide, whatever
/// lies over it. nil without the Screen Recording permission or a window.
/// nil when macOS gives none in time: it can fail to answer at all, and the request would wait forever.
public func windowPicture(pid: pid_t, maxWidth: Double = 1400, seconds: Double = 4) async -> Data? {
    let answered = OSAllocatedUnfairLock(initialState: false)
    return await withCheckedContinuation { done in
        @Sendable func answer(_ picture: Data?) {
            if answered.withLock({ was in defer { was = true }; return !was }) { done.resume(returning: picture) }
        }
        Task.detached { answer(await takeWindowPicture(pid: pid, maxWidth: maxWidth)) }
        Task.detached {
            try? await Task.sleep(for: .seconds(seconds))
            answer(nil)
        }
    }
}

/// A password field is black in the picture, whether its letters show or not.
private func hidingPasswords(_ image: CGImage, window: CGRect, pid: pid_t) -> CGImage {
    let fields = (try? liveTree(frontPid: pid))?.elements.filter { $0.role == SECURE_TEXT_ROLE } ?? []
    guard !fields.isEmpty, window.width > 0, let context = CGContext(
        data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return image }
    let scale = Double(image.width) / window.width
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    for field in fields {
        context.fill(CGRect(
            x: (field.x - window.minX) * scale, y: Double(image.height) - (field.y - window.minY + field.height) * scale,
            width: field.width * scale, height: field.height * scale
        ).insetBy(dx: -2, dy: -2))
    }
    return context.makeImage() ?? image
}

private func takeWindowPicture(pid: pid_t, maxWidth: Double) async -> Data? {
    let kept = keptWindowNumbers(pid: pid)?.mine
    // Front to back. Never another window than the one that is read.
    func isIt(_ window: [String: Any]) -> Bool {
        if let kept { return window[kCGWindowNumber as String] as? Int == kept }
        let bounds = window[kCGWindowBounds as String] as? [String: Double] ?? [:]
        return window[kCGWindowOwnerPID as String] as? pid_t == pid && window[kCGWindowLayer as String] as? Int == 0
            && bounds["Width"] ?? 0 >= 100 && bounds["Height"] ?? 0 >= 60
    }
    func first(_ options: CGWindowListOption) -> CGWindowID? {
        (CGWindowListCopyWindowInfo(options.union(.excludeDesktopElements), kCGNullWindowID) as? [[String: Any]] ?? []).first(where: isIt)?[kCGWindowNumber as String] as? CGWindowID
    }
    // While the person has another app on the full screen, the window is on a desktop that does not show.
    guard let number = first(.optionOnScreenOnly) ?? first(.optionAll),
        let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false),
        let window = content.windows.first(where: { $0.windowID == number })
    else { return nil }
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let configuration = SCStreamConfiguration()
    let width = min(maxWidth, window.frame.width * Double(filter.pointPixelScale))
    configuration.width = Int(width)
    configuration.height = Int((width * window.frame.height / window.frame.width).rounded())
    configuration.showsCursor = false
    guard let image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
    else { return nil }
    return NSBitmapImageRep(cgImage: hidingPasswords(image, window: window.frame, pid: pid)).representation(using: .jpeg, properties: [.compressionFactor: 0.8])
}
