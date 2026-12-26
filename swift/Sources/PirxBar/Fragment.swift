import AppKit
import PirxCore

/// Kawałek ekranu obrysowany przez człowieka, systemowym krzyżykiem macOS.
@MainActor
enum Fragment {
    /// nil, gdy człowiek zrezygnował (Esc).
    static func pick() async -> Data? {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("pirx-\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: file) }
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        tool.arguments = ["-i", "-x", "-t", "jpg", file.path]
        await withCheckedContinuation { done in
            tool.terminationHandler = { _ in done.resume() }
            do { try tool.run() } catch {
                tool.terminationHandler = nil
                done.resume()
            }
        }
        return try? Data(contentsOf: file)
    }

    /// „Skopiuj tekst”: do tego nie trzeba modelu.
    nonisolated static func asksToCopy(_ text: String) -> Bool {
        ["skopiuj", "kopiuj", "skopiuj to", "skopiuj tekst", "kopiuj tekst", "skopiuj ten tekst", "tekst", "copy", "copy the text", "copy text", "text"].contains(foldedWords(text).joined(separator: " "))
    }

    /// Przy pierwszym użyciu macOS przygotowuje model tekstu nawet minutę. Lepiej, gdy nikt nie czeka.
    static func warm() {
        let image = NSImage(size: NSSize(width: 160, height: 40), flipped: false) { frame in
            NSColor.white.setFill()
            frame.fill()
            ("Pirx" as NSString).draw(at: NSPoint(x: 10, y: 8), withAttributes: [.font: NSFont.systemFont(ofSize: 20)])
            return true
        }
        guard let picture = image.tiffRepresentation else { return }
        Task.detached(priority: .background) {
            try? await Task.sleep(for: .seconds(4))
            _ = await text(picture)
        }
    }

    /// Wiersze tekstu z obrazka, od góry.
    nonisolated static func text(_ picture: Data) async -> String {
        await readWholePictureText(picture).map(\.text).joined(separator: "\n")
    }
}
