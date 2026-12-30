import Foundation
import PirxCore
import PirxSession

/// Pokaz bez konta i modelu: znana droga na próbnym pliku. Widać, że Pirx sam otwiera, pisze i zapisuje.
enum Demo {
    static var request: String { L("Pokaż mi, jak pracujesz") }
    private static var file: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(L("Pirx, próbny plik.txt")) }

    /// Plik zawsze zaczyna od nowa; cudzego o tej nazwie nie rusza.
    static func prepare() throws {
        let start = L("To próbny plik. Możesz go usunąć.")
        if FileManager.default.fileExists(atPath: file.path), (try? String(contentsOf: file, encoding: .utf8))?.hasPrefix(start) != true {
            Recipes.shared.forget(request)
            throw CocoaError(.fileWriteFileExists)
        }
        try start.write(to: file, atomically: true, encoding: .utf8)
        Recipes.shared.keepDemo(request, file: file.path, lines: [L("1. Pirx otworzył ten plik w TextEdit."), L("2. Dopisał te wiersze, a Twoja mysz stoi w miejscu."), L("3. Teraz go zapisze. Żaden model nie brał w tym udziału.")])
    }
}
