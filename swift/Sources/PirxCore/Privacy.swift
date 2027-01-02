import ApplicationServices
import AppKit
import Foundation

// ---------------------------------------------------------------------------
// Privacy: password fields and spoken secrets
//
// Secure fields never contribute their value to the tree, the model prompt,
// or the action log. Speech aimed at a password field is replaced with a
// fixed redaction before anything is stored or shown.
// ---------------------------------------------------------------------------

public let SECURE_TEXT_ROLE = "AXSecureTextField"
public let PASSWORD_REDACTION = "(said into a password field, not logged)"

/// True when the role or subrole names a password field.
public func isSecureField(role: String, subrole: String?) -> Bool {
    if role == SECURE_TEXT_ROLE { return true }
    if subrole == SECURE_TEXT_ROLE { return true }
    return false
}

/// The focused control of the frontmost app, when Accessibility can read it.
public struct FocusedField: Sendable, Equatable {
    public var role: String
    public var subrole: String?
    public var label: String
    public var secure: Bool
    /// Part of a web page, in a browser or an app built like one.
    public var inPage: Bool

    public init(role: String, subrole: String? = nil, label: String = "", secure: Bool = false, inPage: Bool = false) {
        self.inPage = inPage
        self.role = role
        self.subrole = subrole
        self.label = label
        self.secure = secure
    }

    public var isTextInput: Bool {
        role == "AXTextField" || role == "AXTextArea" || role == "AXComboBox"
            || subrole == "AXSearchField" || secure
    }

    /// "Przeszukaj pocztę", "Search mail".
    private var searches: Bool {
        words(label).contains { word in
            ["search", "find", "filter", "filtr", "filtruj", "znajdź"].contains(word)
                || ["szukaj", "wyszuk", "przeszuk", "szukan"].contains { word.hasPrefix($0) }
        }
    }

    /// Only searches: an address bar, which can do both, also opens pages.
    public var isSearch: Bool {
        (subrole == "AXSearchField" || searches) && Set(words(label)).isDisjoint(with: ["address", "adres", "adresu", "url", "website"])
    }

    public var isSearchOrAddress: Bool {
        if subrole == "AXSearchField" { return true }
        let named = Set(words(label))
        if searches { return true }
        // The address bar is the browser's own. "Email address" and
        // "Location" on a page are fields of a form.
        return !inPage && !named.contains("email") && !named.isDisjoint(with: ["address", "adres", "adresu", "url", "location"])
    }
}

private let focusedFieldLock = NSLock()

/// Read the focused UI element of `pid`, or of the frontmost app.
public func focusedField(pid: pid_t? = nil) -> FocusedField? {
    focusedFieldLock.lock()
    defer { focusedFieldLock.unlock() }
    guard AXIsProcessTrusted() else { return nil }
    let app: AXUIElement
    if let pid {
        app = AXUIElementCreateApplication(pid)
    } else if let front = NSWorkspace.shared.frontmostApplication {
        app = AXUIElementCreateApplication(front.processIdentifier)
    } else {
        return nil
    }
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    var focused: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
        let focused, CFGetTypeID(focused) == AXUIElementGetTypeID()
    else { return nil }
    return focusedField(of: unsafeDowncast(focused, to: AXUIElement.self))
}

/// What is known of a control that has the focus.
public func focusedField(of element: AXUIElement) -> FocusedField {
    let role = axString(element, kAXRoleAttribute as String) ?? ""
    let subrole = axString(element, kAXSubroleAttribute as String)
    let label = axString(element, kAXTitleAttribute as String)
        ?? axString(element, kAXDescriptionAttribute as String)
        ?? axString(element, kAXPlaceholderValueAttribute as String)
        ?? ""
    return FocusedField(
        role: role, subrole: subrole, label: label,
        secure: isSecureField(role: role, subrole: subrole), inPage: isInPage(element)
    )
}

/// Whether a browser can be believed about its focus. After a page opens in a browser in front, it goes on naming its address bar
/// while the keys go to the page, and one behind can name nothing. `isLast`: a step has just used that very field.
func isBelieved(_ named: FocusedField?, isLast: Bool) -> Bool {
    guard let named else { return false }
    return isLast || named.inPage && named.role != "AXWebArea" || !named.inPage && !named.isTextInput
}

/// Any browser, by its name or by what macOS opens pages with.
public func isBrowser(pid: pid_t) -> Bool {
    NSRunningApplication(processIdentifier: pid).map { isBrowserApp($0.localizedName) || $0.bundleIdentifier.map(opensWebPages) == true } ?? false
}

/// The control that gets the keys: the one the app names or, where a browser cannot be believed, the one on the page that says so
/// itself. nil when none does; `isCutOff`: the page is too long to ask all of it, or the browser did not answer.
public func keyTarget(pid: pid_t, last: AXUIElement? = nil) -> (element: AXUIElement?, isCutOff: Bool) {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    let named = axCopyAttribute(app, kAXFocusedUIElementAttribute as String).0.flatMap(axElement(of:))
    guard isBrowser(pid: pid) else { return (named, false) }
    let mine = workingWindow(of: pid)
    // With the person in another window of the browser it is their field that the browser names.
    let isElsewhere = mine.map { mine in focusedWindow(of: pid).map { !$0.isSame(as: mine) } ?? false } ?? false
    let field = named.map(focusedField(of:)), isLast = named.flatMap { named in last.map { CFEqual(named, $0) } } ?? false
    if !isElsewhere, isBelieved(field, isLast: isLast) { return (named, false) }
    if let last, axCopyAttribute(last, kAXFocusedAttribute as String).0 as? Bool == true, isInPage(last) { return (last, false) }
    let until = Date().addingTimeInterval(0.6)
    guard let mine else { return (nil, true) }
    var around: AXUIElement?, rest = [(mine.element, false)]
    while let (next, wasInPage) = rest.popLast() {
        guard Date() < until else { return (nil, true) }
        let role = axString(next, kAXRoleAttribute as String), inPage = wasInPage || role == "AXWebArea"
        if wasInPage, axCopyAttribute(next, kAXFocusedAttribute as String).0 as? Bool == true {
            // What lies around the control can say it as well.
            guard ["AXGroup", "AXWebArea", "AXScrollArea", "AXList", "AXTable", "AXOutline", "AXToolbar", nil].contains(role) else { return (next, false) }
            around = next
        }
        let (children, error) = axCopyAttribute(next, kAXChildrenAttribute as String)
        if error == AXError.cannotComplete.rawValue { return (nil, true) }
        rest += (children.map(cfArrayElements) ?? []).compactMap(axElement(of:)).reversed().map { ($0, inPage) }
    }
    return (around ?? (isElsewhere || field?.role != "AXWebArea" ? nil : named), false)
}

/// The button that pays where the cursor is: the one that has the keys itself, or the one Enter presses in the form around a
/// field. nil for a search field, so that a list of things to buy asks nothing. `last`: the field a step has just used; an app
/// behind another one often does not say where its cursor is.
public func payingButton(pid: pid_t, last: AXUIElement? = nil, isSpace: Bool = false) -> String? {
    func read(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
    func role(_ element: AXUIElement) -> String { axString(element, kAXRoleAttribute as String) ?? "" }
    func label(_ element: AXUIElement) -> String {
        [kAXTitleAttribute, kAXDescriptionAttribute].lazy.compactMap { axString(element, $0 as String) }.first { !$0.isEmpty }
            ?? (read(element, kAXChildrenAttribute as String) as? [AXUIElement] ?? []).lazy.compactMap { axString($0, kAXValueAttribute as String) }.first ?? ""
    }
    /// A newsletter below a form is no payment.
    func pays(_ label: String) -> Bool { costsMoneyOrAccount(label) && !foldedWords(label).contains { $0.hasPrefix("sub") } }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    // A window that a step has just opened is named by the app before the work moves there.
    if let named = axCopyAttribute(app, kAXFocusedUIElementAttribute as String).0.flatMap(axElement(of:)), ["AXButton", "AXLink"].contains(role(named)), costsMoneyOrAccount(label(named)) { return label(named) }
    let (focused, isCutOff) = keyTarget(pid: pid, last: last)
    // Nobody can say what the key would press.
    if isCutOff { return "?" }
    if let focused, ["AXButton", "AXLink", "AXMenuButton"].contains(role(focused)) {
        let name = label(focused)
        return costsMoneyOrAccount(name) ? name : nil
    }
    let fields: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSecureTextField", "AXCheckBox", "AXRadioButton", "AXPopUpButton"]
    guard !isSpace || focused == nil, var part = focused.flatMap({ fields.contains(role($0)) ? $0 : nil }) ?? last ?? focused else { return nil }
    let field = FocusedField(role: role(part), subrole: axString(part, kAXSubroleAttribute as String), label: label(part), secure: false, inPage: true)
    if field.isSearchOrAddress { return nil }
    // Beside the number of a card is often a button "What is this?": the one that pays can be further up.
    for _ in 0..<14 {
        guard let parent = read(part, kAXParentAttribute as String), CFGetTypeID(parent) == AXUIElementGetTypeID() else { return nil }
        part = unsafeDowncast(parent, to: AXUIElement.self)
        if ["AXWindow", "AXApplication"].contains(role(part)) { return nil }
        var buttons: [String] = [], left = 400, rest = [part]
        while let next = rest.popLast(), left > 0 {
            left -= 1
            if role(next) == "AXButton" { buttons.append(label(next)) } else { rest += (read(next, kAXChildrenAttribute as String) as? [AXUIElement] ?? []).reversed() }
        }
        if let one = buttons.first(where: pays) { return one }
        // A form with a button of its own that sends it, and pays nothing: "Zapisz", "Zaloguj".
        if buttons.contains(where: sendsForm) { return nil }
    }
    return nil
}

/// The button most forms end with. Not "?" or "Pokaż hasło".
private func sendsForm(_ label: String) -> Bool {
    let said = foldedWords(label)
    return ["zapis", "zalog", "wysl", "dalej", "kontynu", "szukaj", "dodaj", "zaloz", "zarejestr", "potwierdz", "zastosuj", "ok", "save", "log", "sign", "send", "next", "continue", "search", "add", "create", "submit", "apply", "register", "confirm"]
        .contains { stem in said.first.map { stem.count > 3 ? $0.hasPrefix(stem) : $0 == stem } ?? false }
}

/// The same for a field of a walked window, as if it had the focus.
public func field(of element: Element) -> FocusedField {
    let subrole = element.ref.flatMap { axString($0.element, kAXSubroleAttribute as String) }
    return FocusedField(
        role: element.role, subrole: subrole, label: element.label,
        secure: isSecureField(role: element.role, subrole: subrole),
        inPage: element.ref.map { isInPage($0.element) } ?? false
    )
}

/// True for a password field. Safari and Mac apps say it with the role, Chrome
/// only with the subrole.
public func isSecret(_ element: Element) -> Bool {
    element.role == SECURE_TEXT_ROLE || field(of: element).secure
}

/// True when `element` lives inside an `AXWebArea` (a browser page or an
/// embedded web view such as Electron or WKWebView).
public func isInWebArea(_ element: Element) -> Bool {
    element.ref.map { isInPage($0.element) } ?? false
}

/// True when a web area is among the elements around this one.
private func isInPage(_ element: AXUIElement) -> Bool {
    var current = element
    for _ in 0..<60 {
        let role = axString(current, kAXRoleAttribute as String)
        if role == "AXWebArea" { return true }
        if role == "AXWindow" || role == "AXApplication" { return false }
        var parent: CFTypeRef?
        guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parent) == .success,
            let parent, CFGetTypeID(parent) == AXUIElementGetTypeID()
        else { return false }
        current = unsafeDowncast(parent, to: AXUIElement.self)
    }
    return false
}

/// True when the current focus is a password field.
public func focusedFieldIsSecure(pid: pid_t? = nil) -> Bool {
    focusedField(pid: pid)?.secure == true
}

/// Replace a transcript with the redaction when it was spoken into a password
/// field. Typed requests are left alone: the user chose to type them.
public func redactIfSecureSpeech(_ text: String, spoken: Bool, pid: pid_t? = nil) -> String {
    guard spoken, focusedFieldIsSecure(pid: pid) else { return text }
    return PASSWORD_REDACTION
}

private func axString(_ element: AXUIElement, _ attribute: String) -> String? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
        let value, CFGetTypeID(value) == CFStringGetTypeID()
    else { return nil }
    return (value as! CFString) as String
}

/// The text the person selected in the app; nil when there is none, or when it
/// is in a password field.
public func selectedText(pid: pid_t, limit: Int = 6000) -> String? {
    guard AXIsProcessTrusted(), focusedField(pid: pid)?.secure != true else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.3)
    var focused: CFTypeRef?, selected: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
        let focused, CFGetTypeID(focused) == AXUIElementGetTypeID(),
        AXUIElementCopyAttributeValue(
            unsafeDowncast(focused, to: AXUIElement.self), kAXSelectedTextAttribute as CFString, &selected
        ) == .success,
        let text = selected as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { return nil }
    return text.count > limit ? text.prefix(limit) + "\u{2026}" : text
}
