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

    /// Wiersze tekstu z obrazka, od góry.
    nonisolated static func text(_ picture: Data) async -> String {
        await readWholePictureText(picture).map(\.text).joined(separator: "\n")
    }
}
