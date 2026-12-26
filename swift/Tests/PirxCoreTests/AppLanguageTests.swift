import Foundation
import Testing
@testable import PirxCore

@Suite struct AppLanguageTests {
    private var english: [String: String] {
        get throws { try JSONDecoder().decode([String: String].self, from: Data(contentsOf: repoRoot().appendingPathComponent("assets/jezyki/en.json"))) }
    }

    @Test("Values go to their places, and an unknown text stays as it is")
    func phrases() {
        let words = ["{} z {} włączonych": "{} of {} on", "W oknie {} jest „{}”": "“{1}” is in {0}"]
        #expect(Phrase("\(2) z \(5) włączonych").text(in: words) == "2 of 5 on")
        #expect(Phrase("W oknie \("Mail") jest „\("a {} b")”").text(in: words) == "“a {} b” is in Mail")
        #expect(Phrase("Nieznane \(1)").text(in: words) == "Nieznane 1")
    }

    @Test("Every text on the screen has its English, with the same values")
    func complete() throws {
        let english = try english
        for (polish, there) in english {
            #expect(polish.components(separatedBy: "{").count == there.components(separatedBy: "{").count, "\(polish)")
        }
        let sources = repoRoot().appendingPathComponent("swift/Sources")
        for folder in ["PirxBar", "PirxSession"] {
            let files = try FileManager.default.contentsOfDirectory(at: sources.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            for file in files where file.pathExtension == "swift" {
                for match in try String(contentsOf: file, encoding: .utf8).matches(of: /[^A-Za-z]L\("((?:[^"\\]|\\[^(])*)"\)/) {
                    let text = String(match.output.1).replacingOccurrences(of: "\\n", with: "\n")
                    #expect(english[text] != nil, "\(file.lastPathComponent): \(text)")
                }
            }
        }
    }
}
