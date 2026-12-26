import PirxCore
import AppKit
import PirxSession

// ---------------------------------------------------------------------------
// PirxBar — Pirx z Claude: jedno pole u góry ekranu
//
//   --mcp                 narzędzia dla innych agentów (uruchamia je agent)
//   --napisy              przygotuj w macOS model do czytania napisów i zakończ
//   --mcp-own <gniazdo>   narzędzia dla naszego Claude (uruchamia je sam Claude)
//   --podglad <folder>    zapisz obrazki wszystkich stanów pola i zakończ
//   --polecenie "tekst"   wykonaj jedno polecenie po starcie
//   --zdarzenia           wypisuj zdarzenia na stderr
//   --widoczny            pole widać na zrzutach ekranu (normalnie nie)
// ---------------------------------------------------------------------------

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == TextModel.argument { TextModel.prepareHere() }
(TextModel.helper, TextModel.folder) = (Bundle.main.executableURL, dataFolder)
if arguments.first == "--mcp" {
    (AgentRelay.appName, AgentRelay.switchPlace) = ("Pirx", L("Konfiguracja › Dodatki › Claude Code i Codex"))
    AgentRelay.run()
}
if arguments.first == "--mcp-own" { AgentRelay.runOwn(arguments.dropFirst().first) }

func argument(_ name: String) -> String? {
    arguments.firstIndex(of: name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
if let folder = argument("--podglad") {
    BarPreview.render(to: URL(fileURLWithPath: folder))
    exit(0)
}
let delegate = AppDelegate()
app.delegate = delegate
app.run()
