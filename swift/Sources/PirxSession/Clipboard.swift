import AppKit
import PirxCore

/// "Przetłumacz to i daj do schowka": the answer is to be pasted somewhere.
public func asksForClipboard(_ text: String) -> Bool {
    let said = foldedWords(text)
    return zip(said, said.dropFirst()).contains { $0 == "do" && $1 == "schowka" || $0 == "to" && $1 == "clipboard" } || text.lowercased().contains("to the clipboard")
}

/// "Przetłumacz to, co mam w schowku": only then is it read. "Schowaj okna" and "daj do schowka" are something else.
func givesClipboard(_ text: String) -> Bool {
    let said = foldedWords(text)
    return said.indices.contains { ["schowek", "schowka", "schowku", "schowkiem"].contains(said[$0]) && !($0 > 0 && said[$0 - 1] == "do") }
        || said.contains("clipboard") && !asksForClipboard(text)
}

/// What was copied last; nil when a password manager marked it as secret.
func clipboardText() -> String? {
    let board = NSPasteboard.general
    let secret = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword"]
    guard board.types?.contains(where: { secret.contains($0.rawValue) }) != true else { return nil }
    return board.string(forType: .string)
}
