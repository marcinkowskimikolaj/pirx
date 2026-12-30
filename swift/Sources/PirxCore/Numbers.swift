import ApplicationServices
import CoreGraphics
import Foundation

// ---------------------------------------------------------------------------
// Numbers: "pokaż numery", then "7"
//
// Every control in view gets a number, and the number alone clicks it. For
// icons without a name, for names nobody wants to say out loud, and for hands
// that cannot use a mouse. No model is asked.
// ---------------------------------------------------------------------------

public enum Numbers {
    public static let most = 99
    private static let roles: Set<String> = [
        "AXButton", "AXLink", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXTextField", "AXTextArea", "AXSearchField", "AXComboBox", "AXSwitch", "AXTab",
        "AXDisclosureTriangle", "AXDateField", "AXTimeField", SECURE_TEXT_ROLE,
    ]

    public static func asksToShow(_ text: String) -> Bool {
        ["pokaz numery", "numery", "ponumeruj", "pokaz cyfry", "show numbers", "numbers", "show the numbers"].contains(foldedWords(text).joined(separator: " "))
    }

    /// "7", "kliknij 7", "numer siedem", "click number 7".
    public static func said(in text: String) -> Int? {
        var words = text.lowercased().split(whereSeparator: { $0.isWhitespace || ".,!?".contains($0) }).map(String.init)
        while let first = words.first, words.count > 1, ["kliknij", "naciśnij", "nacisnij", "wybierz", "w", "numer", "nr", "click", "press", "tap", "choose", "number", "on"].contains(first) { words.removeFirst() }
        let said = words.joined(separator: " ")
        guard let number = Int(said) ?? ["pl", "en"].lazy.compactMap({ Self.spoken(said, $0) }).first, (1...most).contains(number) else { return nil }
        return number
    }
    /// "dwadzieścia jeden", "twenty-one"
    private static func spoken(_ text: String, _ language: String) -> Int? {
        let reader = NumberFormatter()
        (reader.numberStyle, reader.locale) = (.spellOut, Locale(identifier: language))
        return reader.number(from: language == "en" ? text.replacingOccurrences(of: " ", with: "-") : text)?.intValue
    }

    /// The controls that get a number, as one reads: row by row. One of several at the same place counts once.
    public static func controls(in elements: [Element], frame: CGRect?) -> [Element] {
        var taken: [CGRect] = []
        let there = elements.filter { element in
            let box = CGRect(x: element.x, y: element.y, width: element.width, height: element.height)
            guard roles.contains(element.role), element.menu == nil, element.enabled, box.width > 4, box.height > 4,
                frame?.contains(CGPoint(x: box.midX, y: box.midY)) ?? true else { return false }
            if let area = element.area, !CGRect(x: area.x, y: area.y, width: area.width, height: area.height).contains(CGPoint(x: box.midX, y: box.midY)) { return false }
            guard !taken.contains(where: { abs($0.midX - box.midX) < 3 && abs($0.midY - box.midY) < 3 }) else { return false }
            taken.append(box)
            return true
        }
        // Things of one row differ by a few points in height.
        return Array(there.sorted { ($0.center.y / 14).rounded() == ($1.center.y / 14).rounded() ? $0.x < $1.x : $0.center.y < $1.center.y }.prefix(most))
    }

    /// Buttons that say no name, such as icons: the walk of the screen leaves them out, as nobody can ask for them in words.
    public static func unnamed(pid: pid_t, besides known: [Element], budgetMs: Double = 600) -> [Element] {
        guard let window = workingWindow(of: pid)?.element, let frame = workingWindowFrame(pid: pid) else { return [] }
        let refs = Dictionary(grouping: known.compactMap(\.ref?.element), by: CFHash)
        let deadline = DispatchTime.now().uptimeNanoseconds + UInt64(budgetMs * 1_000_000)
        var pending = [window], out: [Element] = []
        while let element = pending.popLast(), out.count < most, DispatchTime.now().uptimeNanoseconds < deadline {
            let attrs = axCopyAttributes(element, ["AXRole", "AXEnabled", "AXPosition", "AXSize", "AXVisibleRows", "AXChildren"]), role = cfToString(attrs["AXRole"]) ?? ""
            if let position = axPoint(attrs["AXPosition"]), let size = axSize(attrs["AXSize"]) {
                let box = CGRect(x: position.0, y: position.1, width: size.0, height: size.1)
                // Nothing in a part that has scrolled away shows either.
                if role != "AXWebArea", box.width > 0, box.height > 0, !box.intersects(frame) { continue }
                if roles.contains(role), attrs["AXEnabled"].flatMap({ $0 as? Bool }) ?? true, refs[CFHash(element)]?.contains(where: { CFEqual($0, element) }) != true {
                    // It can have a name after all, only not one the walk of the screen has come to.
                    var found = Element(id: "", role: role, label: pointedName(element, pid: pid), x: box.minX, y: box.minY, width: box.width, height: box.height, enabled: true, ref: AXRef(element))
                    found.isPointed = true
                    out.append(found)
                    continue
                }
            }
            let rows = attrs["AXVisibleRows"].map(cfArrayElements) ?? []
            pending += (rows.isEmpty ? attrs["AXChildren"].map(cfArrayElements) ?? [] : rows).compactMap(axElement(of:))
        }
        return out
    }
}
