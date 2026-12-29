import Foundation

// ---------------------------------------------------------------------------
// AgentSteps: which steps of a coding agent wait for a click
//
// A person's own words can be their yes: "press Return" sends the message. An
// agent names a control or a key and says nothing about why, so only what the
// step does counts.
// ---------------------------------------------------------------------------

private let grants: Set<String> = [
    "allow", "grant", "authorize", "authorise", "permit", "accept", "approve", "agree", "trust",
]
private let refusals: Set<String> = ["don", "dont", "don't", "don\u{2019}t", "not", "never", "deny", "no"]

/// True for a button that gives a permission or agrees to something. Whether
/// it is about cookies or the camera, its name does not say.
func givesPermission(_ element: Element) -> Bool {
    guard element.role != "AXStaticText", element.on != true else { return false }
    if takesTheLeast(element.label) { return false }
    if grantsInPolish(element.label) { return true }
    let label = words(element.label)
    // Longer names are titles of rows and cards.
    guard let first = label.first, label.count <= 6, !refusals.contains(first) else { return false }
    // "Allow" as a link does the same; "How to grant access" is an article.
    return element.role == "AXLink" ? grants.contains(first) : !grants.isDisjoint(with: label)
}

/// With ⌘, and with ⇧ or ⌥ too: moving, finding, copying, undoing, opening and saving.
private let harmlessShortcuts: Set<String> = [
    "a", "c", "v", "x", "z", "f", "g", "t", "n", "o", "s", "r", "l", "p", "b", "i", "u", "y", "[", "]", "=", "+", "-", ",",
    "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "up", "down", "left", "right", "home", "end", "pageup", "pagedown", "tab", "return",
]

/// Return is a new line there and nothing else.
private func isEditor(_ name: String?) -> Bool {
    ["TextEdit", "Notatki", "Notes", "Pages", "Numbers", "Keynote", "Microsoft Word", "Microsoft Excel", "Microsoft PowerPoint", "Obsidian", "Typora",
        "Xcode", "Code", "Cursor", "Zed", "BBEdit", "LibreOffice"].contains(name ?? "")
}

/// The same without those that have a chat inside, where Return sends.
func isDocumentEditor(_ name: String?) -> Bool { isEditor(name) && !["Code", "Cursor", "Zed"].contains(name ?? "") }

/// Whether a line break in typed text must not be a Return: in a chat, a mail
/// or a web page that could send what is written so far.
public func breaksLinesSoftly(appName: String?, focused: FocusedField?) -> Bool {
    // There a new item of a list needs the real Return.
    if isDocumentEditor(appName), focused?.inPage == true { return false }
    return isChatOrMailApp(appName) || focused.map(\.inPage) ?? true
}

/// True for a file or a line of a list: its name is content, such as the
/// subject of a mail, and a click only selects it.
private func isContent(_ element: Element, in app: String?) -> Bool {
    app == "Finder" && ["AXImage", "AXRow", "AXCell"].contains(element.role)
        || ["AXRow", "AXCell"].contains(element.role) && words(element.label).count > 6
        || namesListItem(element)
}

/// True for a check box that is called by all of its row: "unread, Anna, Your
/// order, 12 Dec". Ticking it selects the mail, whatever its subject says. One
/// that begins with what it does ("Allow access to ...") is a switch, and a
/// short name can be a button that acts at once: "Subscribe".
public func namesListItem(_ element: Element) -> Bool {
    guard element.role == "AXCheckBox" else { return false }
    let said = words(element.label), inRow = element.ref?.isInRow == true
    let start = said.prefix(inRow ? 1 : 3).joined(separator: " ")
    guard !needsConfirmation(task: "", label: start), !grantsInPolish(start), grants.isDisjoint(with: said.prefix(3)) else { return false }
    return inRow ? said.count > 2 : said.count > 4 && element.label.count { $0 == "," } >= 2
}

private let asking: Set<String> = ["jak", "czy", "dlaczego", "kiedy", "gdzie", "co", "how", "why", "when", "where", "what"]

/// A link or button that is a whole card says what it does at one of its ends,
/// if at all; the rest is a title.
private func shortened(_ element: Element) -> Element {
    let said = words(element.label)
    guard ["AXLink", "AXButton"].contains(element.role), said.count > 12 else { return element }
    var short = element
    // "How to buy a flat ..." is an article.
    short.label = element.role == "AXLink" && asking.contains(said[0]) ? said[0] : (said.prefix(4) + said.suffix(4)).joined(separator: " ")
    return short
}

/// True when an agent's step needs the person's click.
public func agentStepNeedsConfirmation(
    _ action: PlannedAction, frontAppName: String?, bundleId: String? = nil, focused: FocusedField?,
    dialog: @autoclosure () -> String? = nil
) -> Bool {
    if runsCode(name: frontAppName, bundleId: bundleId) {
        // Any of these can start a build or reach the editor's own terminal,
        // and nothing on the screen says for certain which do.
        switch action {
        case .click, .clickPoint, .press, .type, .drag: return true
        default: break
        }
    }
    func risky(_ action: PlannedAction, focused: FocusedField?) -> Bool {
        needsConfirmationAction(
            task: "", action: action, frontAppName: frontAppName, bundleId: bundleId, focused: focused, dialog: dialog()
        )
    }
    // "Wymaż wszystko" is the AC key there.
    if case .click = action, ["Kalkulator", "Calculator"].contains(frontAppName) { return false }
    if case .click(let element, _, _) = action, isContent(element, in: frontAppName) || fieldRoles.contains(element.role) { return false }
    // A field without a name is called by what is in it: "zapłacone" there is
    // no button. Going into it and writing sends nothing yet.
    var action = action
    if case .click(let element, let x, let y) = action { action = .click(element: shortened(element), x: x, y: y) }
    if case .type(let text, var field?) = action, fieldRoles.contains(field.role) {
        field.label = ""
        action = .type(text: text, into: field)
    }
    if risky(action, focused: focused) { return true }
    switch action {
    case .click(let element, _, _):
        return givesPermission(element)
    case .clickPoint(let x, let y, let target):
        // "OK" in a picture agrees to what the dialog asks, as the button does.
        return isRiskyDialog(dialog())
            || givesPermission(Element(id: "", role: "AXButton", label: target, x: x, y: y, width: 0, height: 0, enabled: true))
    case .drag(_, let element) where !fieldRoles.contains(element.role):
        // "Slide to pay". What is written in a drawing area is no name.
        return needsConfirmation(task: "", label: element.label) || givesPermission(element)
    // Asked about above, where it could lose something.
    case .press(let combo) where combo.keys == "cmd+w": return false
    case .press(let combo) where combo.modifiers.contains("command") || combo.modifiers.contains("control"):
        // ⇧⌘D sends in Mail. What a shortcut does no one says, so only well-known ones go through.
        return !harmlessShortcuts.contains(combo.key) || combo.modifiers.contains("control") && combo.key != "tab"
    case .press(let combo) where ["delete", "forwarddelete"].contains(combo.key):
        // In a list it deletes what is selected.
        return focused?.isTextInput != true
    case .press(let combo) where ["return", "enter", "space"].contains(combo.key):
        // Presses the button that has the focus, whichever that is.
        guard let focused else { return true }
        guard !focused.isTextInput, ["AXButton", "AXLink", "AXCheckBox", "AXMenuItem"].contains(focused.role)
        else { return false }
        guard !focused.label.isEmpty else { return true }
        let button = Element(
            id: "", role: focused.role, label: focused.label, x: 0, y: 0, width: 0, height: 0, enabled: true
        )
        return needsConfirmation(task: "", label: button.label) || isRiskyControl(button) || isUnaskedChange(task: "", element: button)
            || givesPermission(button)
    case .openURL(let url, _):
        // An address can carry away what was on the screen.
        guard let parts = URLComponents(string: url) else { return true }
        return parts.path.count + (parts.query?.count ?? 0) + (parts.fragment?.count ?? 0) > 150
    // Typed with ⇧Return where Return is known to send, and plainly in editors.
    // Anywhere else nobody knows what a line break does.
    case .type(let text, let into) where text.contains("\n") && !isEditor(frontAppName)
        && !breaksLinesSoftly(appName: frontAppName, focused: into.map(field(of:)) ?? focused):
        return true
    case .type(let text, let into) where text.contains("\t") || text.contains("\r"):
        // A line break can send what is in the field.
        return risky(.press(KeyCombo(modifiers: [], key: "return")), focused: into.map(field(of:)) ?? focused)
    default:
        return false
    }
}

/// "Zamknij wszystkie karty z localhost", "close the other tabs".
public func asksToCloseTabs(_ task: String) -> Bool {
    let said = foldedWords(task)
    return said.contains { $0.hasPrefix("zamkn") || $0.hasPrefix("pozamyk") || $0.hasPrefix("clos") } && said.contains { $0.hasPrefix("kart") || $0.hasPrefix("zakladk") || ["tab", "tabs"].contains($0) }
}

/// The button does by name what the request asked for: "Wypisz się" after "wypisz mnie z newsletterów", "Załóż konto"
/// after "załóż mi konto". Never for money, and never for what takes something away for good.
public func isAskedByName(_ task: String, label: String) -> Bool {
    func says(_ text: String, _ starts: [String]) -> Bool { foldedWords(text).contains { word in starts.contains { word.hasPrefix($0) } } }
    guard !says(label, ["kup", "zapl", "plac", "platn", "zamow", "usun", "skasuj", "zamkn", "przele", "wyslij", "opublik", "pay", "buy", "order", "purchas", "delet", "remov", "close", "deactiv", "send", "publish", "checkout", "subskryb", "subscri", "abonament", "trial", "premium", "probn"]) else { return false }
    let leaving = ["wypisz", "wypisa", "unsubscr"], joining = ["zaloz", "zakladaj", "utworz", "zarejestr", "rejestr", "zalogu", "create", "register", "sign", "login"], account = ["kont", "account", "zarejestr", "rejestr", "zalogu", "register", "sign", "login"]
    if says(label, leaving) { return says(task, leaving) }
    return says(label, joining) && says(label, account) && says(task, joining) && says(task, account)
}

public func isBrowserApp(_ name: String?) -> Bool {
    ["Safari", "Google Chrome", "Firefox", "Microsoft Edge", "Brave Browser", "Arc", "Opera", "Vivaldi", "Chromium", "Orion", "Zen", "Dia", "Comet", "Helium"].contains(name ?? "") || name?.hasPrefix("Google Chrome ") == true || name?.hasPrefix("Firefox ") == true
}

/// Why an agent may not press this; nil when it may. These leave the app it
/// was allowed to use, for the search of the whole Mac or another app.
public func agentKeyRefusal(_ combo: KeyCombo) -> String? {
    // These lock the Mac, log out or force apps to quit, even when they are sent to one app alone.
    let held = Set(combo.modifiers)
    if combo.key == "q" && held.contains("command") && (held.contains("control") || held.contains("shift"))
        || combo.key == "escape" && held.isSuperset(of: ["command", "option"]) {
        return "\(combo.display) locks the Mac, logs out or forces apps to quit. Only the person does that."
    }
    let leaves = combo.key == "space" && !combo.modifiers.filter { $0 != "shift" }.isEmpty
        || combo.key == "tab" && combo.modifiers.contains("command")
    return leaves ? "\(combo.display) leaves the app. Use `open` to go to another one." : nil
}

/// The keys an agent named, such as "cmd+shift+t"; nil when there are none.
public func agentKeys(_ name: String) -> KeyCombo? {
    KeyCombo(machine: normalizeComboNotation(name)).flatMap { $0.isPressable ? $0 : nil }
}

/// The lines an agent wants drawn; nil when one leaves the area, is no line,
/// or there are too many.
public func agentLines(_ lines: [[[Double]]]) -> [[CGPoint]]? {
    guard !lines.isEmpty, lines.count <= 200, lines.reduce(0, { $0 + $1.count }) <= 4000 else { return nil }
    var out: [[CGPoint]] = []
    for line in lines {
        guard !line.isEmpty, line.allSatisfy({ $0.count == 2 && $0.allSatisfy { (0...1).contains($0) } }) else { return nil }
        out.append(line.map { CGPoint(x: $0[0], y: $0[1]) })
    }
    return out
}

/// The part of `element` that shows: inside its scrolled area and the window.
public func visibleFrame(of element: Element, window: CGRect?) -> CGRect? {
    var frame = CGRect(x: element.x, y: element.y, width: element.width, height: element.height)
    if let area = element.area {
        frame = frame.intersection(CGRect(x: area.x, y: area.y, width: area.width, height: area.height))
    }
    if let window { frame = frame.intersection(window) }
    return frame.isNull || frame.width < 1 || frame.height < 1 ? nil : frame
}

/// Text with nothing in it that is a key rather than a character; nil when
/// there is. Line breaks and tabs are text.
public func agentText(_ text: String) -> String? {
    let text = text.replacingOccurrences(of: "\r\n", with: "\n")
    let isPlain = text.unicodeScalars.allSatisfy { scalar in
        scalar == "\n" || scalar == "\t"
            || scalar.properties.generalCategory != .control && !(0xF700...0xF8FE).contains(scalar.value)
    }
    return isPlain ? text : nil
}
