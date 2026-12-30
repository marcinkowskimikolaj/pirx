import AppKit
import ApplicationServices
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// AX actions: press and insert through Accessibility before posting CGEvents
//
// A button or link that exposes AXPress can be activated without moving the
// pointer. Text fields can take AXSelectedText. CGEvents remain the fallback.
// ---------------------------------------------------------------------------

public enum AXActions {
    public static let messagingTimeout: Float = axMessagingTimeout

    /// Press a walked element. The element itself is addressed, so the cost
    /// does not depend on the size of the app.
    public static func press(_ element: Element, pid: pid_t) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard let ref = element.ref else {
            return press(
                at: CGPoint(x: element.center.x, y: element.center.y), pid: pid, label: element.label
            )
        }
        return press(ref.element)
    }

    /// Choose a command of a closed menu. There is no click to fall back on.
    public static func choose(_ command: Element) -> Bool {
        guard AXIsProcessTrusted(), let ref = command.ref else { return false }
        return press(ref.element)
    }
    static func choose(_ command: AXRef) -> Bool { press(command.element) }

    /// Press the element under `point` whose label matches, when it supports
    private static func read(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
    private static func children(_ element: AXUIElement) -> [AXUIElement] { read(element, kAXChildrenAttribute as String) as? [AXUIElement] ?? [] }

    static func exists(_ ref: AXRef) -> Bool { ref.isAlive }
    static func move(_ window: AXRef, to point: CGPoint) {
        var point = point
        if let value = AXValueCreate(.cgPoint, &point) { AXUIElementSetAttributeValue(window.element, kAXPositionAttribute as CFString, value) }
    }

    /// The window a sheet hangs on.
    static func window(under sheet: AXRef) -> AXRef? {
        var element = sheet.element
        for _ in 0..<4 {
            guard let above = read(element, kAXParentAttribute as String), CFGetTypeID(above) == AXUIElementGetTypeID() else { return nil }
            element = unsafeDowncast(above, to: AXUIElement.self)
            if TargetReader.text(element, "AXRole") == "AXWindow" { return AXRef(element) }
        }
        return nil
    }
    /// Whether a tab is the one its window shows.
    static func isShown(_ tab: AXRef) -> Bool { (read(tab.element, kAXValueAttribute as String) as? NSNumber)?.boolValue == true }

    /// The tab a window of a browser shows.
    static func shownTab(in window: AXRef) -> AXRef? {
        AXUIElementSetMessagingTimeout(window.element, messagingTimeout)
        var pending = [(window.element, 0)]
        while let (element, depth) = pending.popLast() {
            let role = read(element, kAXRoleAttribute as String) as? String
            if role == "AXRadioButton" {
                if isShown(AXRef(element)), read(element, kAXSubroleAttribute as String) as? String == "AXTabButton" || tabCloser(element) != nil { return AXRef(element) }
            } else if role != "AXWebArea", depth < 14 { pending += children(element).map { ($0, depth + 1) } }
        }
        return nil
    }

    /// The tabs of a window of a browser. None when it has only one page and shows no bar for them, as in Safari.
    /// The field for the address: the first one of the window that is no part of the page.
    static func addressField(in window: AXRef) -> AXUIElement? {
        var level = [window.element], seen = 0
        while !level.isEmpty, seen < 300 {
            var next: [AXUIElement] = []
            for element in level {
                seen += 1
                let role = read(element, kAXRoleAttribute as String) as? String
                if role == "AXTextField" { return element }
                if role != "AXWebArea" { next += children(element) }
            }
            level = next
        }
        return nil
    }
    static func tabs(in window: AXRef) -> [AXRef] {
        guard let shown = shownTab(in: window), let bar = read(shown.element, kAXParentAttribute as String), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return [] }
        return children(unsafeDowncast(bar, to: AXUIElement.self)).filter { read($0, kAXRoleAttribute as String) as? String == "AXRadioButton" }.map { AXRef($0) }
    }
    /// By its own button, whether it shows or not.
    static func close(_ tab: AXRef) {
        if let close = tabCloser(tab.element) { AXUIElementPerformAction(tab.element, close as CFString) } else if let button = children(tab.element).last(where: { read($0, kAXRoleAttribute as String) as? String == "AXButton" }) {
            AXUIElementPerformAction(button, kAXPressAction as CFString)
        }
    }

    static func closeWindow(_ window: AXRef) {
        guard let button = read(window.element, kAXCloseButtonAttribute as String), CFGetTypeID(button) == AXUIElementGetTypeID() else { return }
        AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString)
    }

    static func showTab(_ tab: AXRef) { AXUIElementPerformAction(tab.element, kAXPressAction as CFString) }

    /// Close the tab that shows: by its own button, by the menu, or by `key`, the shortcut sent to its window. A browser
    /// behind another app greys out the menu at times. The last two only when that window has the keys (`byKeys`).
    /// True only once the tab is gone, which takes a while there; nil when there was no way.
    static func closeTab(pid: pid_t, byKeys: Bool, key: () -> Void) -> Bool? {
        guard let window = workingWindow(of: pid), let tab = shownTab(in: window) else { return nil }
        func isGone(within seconds: Double) -> Bool {
            let end = Date().addingTimeInterval(seconds)
            repeat {
                if !isShown(tab) { return true }
                usleep(60_000)
            } while Date() < end
            return false
        }
        if let close = tabCloser(tab.element) {
            AXUIElementPerformAction(tab.element, close as CFString)
        } else if let button = children(tab.element).last(where: { read($0, kAXRoleAttribute as String) as? String == "AXButton" }) {
            AXUIElementPerformAction(button, kAXPressAction as CFString)
        } else if !byKeys {
            return nil
        } else {
            // Behind another app a browser takes the command of its menu and at times does nothing with it. What it does,
            // it does at once: after this wait the shortcut closes this tab and not the one next to it.
            if let combo = KeyCombo(machine: "cmd+w"), let command = PirxCore.menuCommand(for: combo, pid: pid), choose(command), isGone(within: 2.5) { return true }
            key()
        }
        return isGone(within: 4)
    }

    /// Safari has no button there, but an action of the tab itself.
    private static func tabCloser(_ tab: AXUIElement) -> String? {
        var names: CFArray?
        AXUIElementCopyActionNames(tab, &names)
        return (names as? [String])?.first { $0.contains("_closeButtonClicked") }
    }

    /// `onlySmall`: a press lands in the middle of a control. In a drawing or a map that is another place than the one meant.
    public static func press(at point: CGPoint, pid: pid_t, label: String?, onlySmall: Bool = false) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard !theirWindowCovers(point, pid: pid), let hit = element(at: point, pid: pid, label: label) else { return false }
        if onlySmall {
            guard ["AXButton", "AXLink", "AXMenuItem", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXTab"].contains(string(hit, kAXRoleAttribute as String) ?? "") else { return false }
        }
        return press(hit)
    }

    private static func press(_ element: AXUIElement) -> Bool {
        guard !SystemPrompts.owns(element) else { return false }
        AXUIElementSetMessagingTimeout(element, messagingTimeout)
        var actions: CFArray?
        guard AXUIElementCopyActionNames(element, &actions) == .success,
            let names = actions as? [String], names.contains(kAXPressAction as String)
        else { return false }
        switch AXUIElementPerformAction(element, kAXPressAction as CFString) {
        case .success:
            return true
        case .cannotComplete:
            // The press was delivered but the app did not answer in time -
            // typically a button that opens a modal dialog. Clicking as well
            // would press it twice.
            return true
        default:
            return false
        }
    }

    /// The focus for text that is typed next, with the cursor where a person would expect it.
    private static func putCursor(in field: Element, _ hit: AXUIElement, secure: Bool, pid: pid_t) {
        let wasFocused = isTrue(hit, kAXFocusedAttribute as String)
        // Safari puts the cursor at the end of a field that gets the focus it has already, and what was selected is no longer.
        if !isFocused(field, pid: pid), !hasSelection(field) { _ = AXUIElementSetAttributeValue(hit, kAXFocusedAttribute as CFString, kCFBooleanTrue) }
        // Safari selects all of a page's field when it gets the focus. Nobody
        // chose that text, so it must not be replaced: go to its end instead.
        // Native fields, such as an address bar, are meant to be replaced.
        if !secure, !wasFocused, !hasSelection(field), string(hit, kAXSelectedTextAttribute as String)?.isEmpty == false,
            isInWebPage(hit), let value = string(hit, kAXValueAttribute as String) {
            _ = select(CFRange(location: value.utf16.count, length: 0), in: hit)
        }
    }

    /// Ready for keys: a text field of a page, which hears each of them. False for a password and for whatever is no such field.
    static func readyForKeys(_ field: Element, pid: pid_t) -> Bool {
        guard ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox"].contains(field.role), let hit = field.ref?.element, isInWebPage(hit),
            !isSecureField(role: string(hit, kAXRoleAttribute as String) ?? "", subrole: string(hit, kAXSubroleAttribute as String)) else { return false }
        putCursor(in: field, hit, secure: false, pid: pid)
        for _ in 0..<8 {
            if isFocused(field, pid: pid) { return true }
            usleep(15_000)
        }
        return false
    }

    /// Focus `field` and insert `text` through AXSelectedText, falling back to
    /// AXValue only on a non-secure field that is confirmed empty or has its
    /// entire value selected.
    public static func insert(_ text: String, into field: Element, pid: pid_t) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let found = field.ref?.element ?? element(
            at: CGPoint(x: field.center.x, y: field.center.y), pid: pid, label: field.label
        )
        guard let hit = found else { return false }
        AXUIElementSetMessagingTimeout(hit, messagingTimeout)
        let role = string(hit, kAXRoleAttribute as String) ?? ""
        let secure = isSecureField(role: role, subrole: string(hit, kAXSubroleAttribute as String))
        putCursor(in: field, hit, secure: secure, pid: pid)
        let before = string(hit, kAXValueAttribute as String)
        let beforeSelected = secure ? nil : string(hit, kAXSelectedTextAttribute as String)
        // In an editor of a page Firefox puts the new words in the place of all the old ones, not of the selected ones.
        if !secure, before?.isEmpty == false, NSRunningApplication(processIdentifier: pid)?.bundleIdentifier?.hasPrefix("org.mozilla.") == true { return false }
        let inserted = AXUIElementSetAttributeValue(
            hit, kAXSelectedTextAttribute as CFString, text as CFTypeRef
        ) == .success
        // Web fields (Safari) and NSSecureTextField can report .success for
        // AXSelectedText without changing the field. Trust the write only when
        // the readback shows a change (or the field cannot be read at all);
        // otherwise let the caller click and post keystrokes.
        if inserted, landed(text, in: hit, secure: secure, before: before, beforeSelected: beforeSelected) {
            return true
        }
        // A line of a document in a page takes a value for the whole of it: all the other lines would be gone.
        guard canOverwriteWithAXValue(secure: secure, before: before, beforeSelected: beforeSelected),
            // And an editor of a page never hears of a value: the words show, and are not there when the page sends them.
            before?.isEmpty == true && role != "AXTextArea" && self.field(around: hit) == nil || !isInWebPage(hit)
        else { return false }
        let set = AXUIElementSetAttributeValue(hit, kAXValueAttribute as CFString, text as CFTypeRef) == .success
        return set && landed(text, in: hit, secure: false, before: before, beforeSelected: beforeSelected)
    }

    /// Setting AXValue replaces the entire field, so it is only safe as an
    /// insertion fallback on a non-secure field that is confirmed empty or has
    /// its entire value selected.
    static func canOverwriteWithAXValue(secure: Bool, before: String?, beforeSelected: String?) -> Bool {
        !secure && (before == "" || (before != nil && beforeSelected == before))
    }

    /// Whether an AX insertion of `text` took effect given the field's readable
    /// value (and selection for non-secure fields) before and after the write.
    static func insertionLanded(
        text: String,
        secure: Bool,
        before: String?,
        beforeSelected: String? = nil,
        after: String?,
        afterSelected: String? = nil
    ) -> Bool {
        if text.isEmpty { return true }
        guard let after else { return true }
        if secure {
            guard let before else { return true }
            return after != before
        }
        // An editor in a page makes a paragraph of each line: typed again for that, the text would stand there twice.
        func plain(_ text: String) -> String { text.filter { !$0.isWhitespace } }
        guard plain(after).contains(plain(text)) else { return false }
        guard let before else { return true }
        if after != before { return true }
        // Replacing a selection identical to `text` leaves AXValue unchanged
        // while collapsing the selection to empty.
        return beforeSelected == text && afterSelected?.isEmpty == true
    }

    /// Where a control is, once it shows. One scrolled out of a panel of a page is told as a line one point high on the
    /// edge of that panel, and a click there lands on the edge.
    static func unclippedFrame(of ref: AXRef) -> CGRect? {
        func isClipped(_ frame: CGRect) -> Bool { min(frame.width, frame.height) < 4 }
        guard let first = frame(of: ref) else { return nil }
        guard isClipped(first) else { return first }
        AXUIElementPerformAction(ref.element, "AXScrollToVisible" as CFString)
        var last = first
        for _ in 0..<12 {
            usleep(50_000)
            guard let now = frame(of: ref) else { return nil }
            // A page can scroll smoothly: it is there once it stands still.
            if !isClipped(now), now == last { return now }
            last = now
        }
        return nil
    }

    /// Where a control stands once the page has come to rest after the click at `since`; nil when it is gone.
    static func stillFrame(of ref: AXRef, from first: CGRect, pid: pid_t, since: Double) -> CGRect? {
        let app = AXUIElementCreateApplication(pid), began = LiveClock.nowMs()
        AXUIElementSetMessagingTimeout(app, 0.3)
        var frame = first, unchangedSince = max(since, began - 100)
        while LiveClock.nowMs() - since < 1000, LiveClock.nowMs() - unchangedSince < 170 {
            // Asked what is there, a browser looks again.
            var hit: AXUIElement?
            AXUIElementCopyElementAtPosition(app, Float(frame.midX), Float(frame.midY), &hit)
            usleep(30_000)
            guard let now = Self.frame(of: ref) else { return nil }
            if now != frame { (frame, unchangedSince) = (now, LiveClock.nowMs()) }
        }
        return frame
    }

    /// Whether anything can be typed into this combo box. A page also calls a list so that it has drawn itself; Chrome and
    /// Safari say of the other kind what can be edited in it. Firefox does not tell, so there it counts as a field.
    static func takesText(_ field: AXRef) -> Bool {
        var pid: pid_t = 0
        guard isInWebPage(field.element), AXUIElementGetPid(field.element, &pid) == .success,
            NSRunningApplication(processIdentifier: pid)?.bundleIdentifier?.hasPrefix("org.mozilla.") != true else { return true }
        return read(field.element, "AXEditableAncestor") != nil
    }

    /// A field for text, and no list that is only called one.
    static func isTextField(_ element: Element) -> Bool { fieldRoles.contains(element.role) && (element.role != "AXComboBox" || element.ref.map(takesText) ?? true) }

    /// All of a plain field of a page at once, without the focus. Not in an editor, which never hears of it. Nil: it was not
    /// taken; false: it was, but the page does not say so. Chrome describes nothing new of a page that is hidden.
    static func setWhole(_ value: String, in field: Element) -> Bool? {
        guard ["AXTextField", "AXSearchField"].contains(field.role), let hit = field.ref?.element, isInWebPage(hit),
            !isSecureField(role: string(hit, kAXRoleAttribute as String) ?? "", subrole: string(hit, kAXSubroleAttribute as String)),
            AXUIElementSetAttributeValue(hit, kAXValueAttribute as CFString, value as CFTypeRef) == .success else { return nil }
        for _ in 0..<20 {
            if string(hit, kAXValueAttribute as String) == value { return true }
            usleep(25_000)
        }
        return false
    }

    /// True when `field` has the focus and some of its text is selected.
    static func hasSelection(_ field: Element, pid: pid_t) -> Bool {
        guard let ref = field.ref, isFocused(field, pid: pid) else { return false }
        return string(ref.element, kAXSelectedTextAttribute as String)?.isEmpty == false
    }

    /// Select what a password field holds, so that typing replaces it: added
    /// to the old password, the new one would be wrong. False when `field` is
    /// no password field, is empty or does not have the focus.
    static func selectPassword(in field: Element, pid: pid_t) -> Bool {
        guard let hit = field.ref?.element,
            isSecureField(
                role: string(hit, kAXRoleAttribute as String) ?? "",
                subrole: string(hit, kAXSubroleAttribute as String)
            ),
            let length = string(hit, kAXValueAttribute as String)?.utf16.count, length > 0,
            isFocused(field, pid: pid)
        else { return false }
        return select(CFRange(location: 0, length: length), in: hit)
    }

    /// Select `range`. True when the field reads it back: some take a moment.
    private static func select(_ range: CFRange, in field: AXUIElement) -> Bool {
        var wanted = range
        guard let value = AXValueCreate(.cfRange, &wanted),
            AXUIElementSetAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, value) == .success
        else { return false }
        for attempt in 0..<4 {
            if attempt > 0 { usleep(40_000) }
            var read: CFTypeRef?
            var now = CFRange()
            if AXUIElementCopyAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, &read) == .success,
                let read, CFGetTypeID(read) == AXValueGetTypeID(),
                AXValueGetValue(read as! AXValue, .cfRange, &now),
                now.location == range.location, now.length == range.length { return true }
        }
        return false
    }

    private static func isTrue(_ element: AXUIElement, _ attribute: String) -> Bool {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success
            && (value as? Bool) == true
    }

    private static func isInWebPage(_ element: AXUIElement) -> Bool {
        var current = element
        for _ in 0..<60 {
            var parent: CFTypeRef?
            guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parent) == .success,
                let parent, CFGetTypeID(parent) == AXUIElementGetTypeID()
            else { return false }
            current = parent as! AXUIElement
            if string(current, kAXRoleAttribute as String) == "AXWebArea" { return true }
        }
        return false
    }

    /// Where a control is now; nil once it is gone.
    public static func frame(of ref: AXRef) -> CGRect? {
        AXUIElementSetMessagingTimeout(ref.element, 0.2)
        var place: CFTypeRef?, size: CFTypeRef?, origin = CGPoint.zero, extent = CGSize.zero
        guard AXUIElementCopyAttributeValue(ref.element, kAXPositionAttribute as CFString, &place) == .success,
            AXUIElementCopyAttributeValue(ref.element, kAXSizeAttribute as CFString, &size) == .success, let place, let size,
            CFGetTypeID(place) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID(),
            AXValueGetValue(place as! AXValue, .cgPoint, &origin), AXValueGetValue(size as! AXValue, .cgSize, &extent), extent.width > 0, extent.height > 0
        else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    /// Put the cursor into `field` without a click; false when it did not get there.
    static func focus(_ field: Element, pid: pid_t) -> Bool {
        guard let ref = field.ref else { return false }
        AXUIElementSetMessagingTimeout(ref.element, messagingTimeout)
        guard AXUIElementSetAttributeValue(ref.element, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success else { return false }
        for _ in 0..<5 {
            if isFocused(field, pid: pid) { return true }
            usleep(15_000)
        }
        return false
    }

    /// True when typing goes to `field`.
    static func isFocused(_ field: Element, pid: pid_t) -> Bool {
        guard let ref = field.ref else { return false }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, messagingTimeout)
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success, let focused { return CFEqual(focused, ref.element) }
        // Safari behind the front app names no field, but the field knows.
        return saysFocused(ref.element)
    }

    /// The same, or part of a field that does: in Typora each line is a field
    /// inside the document's. It does not say that the cursor is in this part.
    static func isInFocus(_ field: AXUIElement) -> Bool { saysFocused(field) || self.field(around: field).map(saysFocused) == true }

    /// Words are marked in it, and what is typed takes their place.
    static func hasSelection(_ field: Element) -> Bool {
        guard let ref = field.ref, isInFocus(ref.element) else { return false }
        var value: CFTypeRef?, range = CFRange()
        guard AXUIElementCopyAttributeValue(ref.element, kAXSelectedTextRangeAttribute as CFString, &value) == .success, let value, CFGetTypeID(value) == AXValueGetTypeID(),
            AXValueGetValue(value as! AXValue, .cfRange, &range)
        else { return false }
        // The other lines of the document answer too, with a range that is not theirs.
        guard range.length > 0, let text = string(ref.element, kAXValueAttribute as String), range.location + range.length <= (text as NSString).length,
            let marked = string(ref.element, kAXSelectedTextAttribute as String)
        else { return false }
        return !marked.isEmpty && text.contains(marked)
    }

    /// The outermost text area a control is part of.
    static func field(around part: AXUIElement) -> AXUIElement? {
        var found: AXUIElement?, next = part
        AXUIElementSetMessagingTimeout(part, messagingTimeout)
        for _ in 0..<8 {
            var parent: CFTypeRef?
            guard AXUIElementCopyAttributeValue(next, kAXParentAttribute as CFString, &parent) == .success, let parent, CFGetTypeID(parent) == AXUIElementGetTypeID() else { break }
            next = (parent as! AXUIElement)
            if string(next, kAXRoleAttribute as String) == "AXTextArea" { found = next }
        }
        return found
    }

    static func saysFocused(_ field: AXUIElement) -> Bool {
        var value: CFTypeRef?
        AXUIElementSetMessagingTimeout(field, messagingTimeout)
        return AXUIElementCopyAttributeValue(field, kAXFocusedAttribute as CFString, &value) == .success && value as? Bool == true
    }

    /// False when `element` is scrolled out of view, so that a click at its
    /// place would land on something else.
    static func isInView(_ element: Element, pid: pid_t) -> Bool {
        let center = CGPoint(x: element.center.x, y: element.center.y)
        if let area = element.area,
            !CGRect(x: area.x, y: area.y, width: area.width, height: area.height).contains(center) { return false }
        return PirxCore.workingWindowFrame(pid: pid)?.contains(center) ?? true
    }

    /// A field without a name goes by its own words, which are others in the next document.
    static func isNamedByContent(_ field: Element) -> Bool {
        guard hasNoName(field), let ref = field.ref?.element, let value = string(ref, kAXValueAttribute as String), !value.isEmpty else { return false }
        return cleanLabel(value).hasPrefix(field.label.prefix(40)) || field.label.isEmpty
    }

    static func hasNoName(_ field: Element) -> Bool {
        guard fieldRoles.contains(field.role), let ref = field.ref?.element else { return false }
        return [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute].allSatisfy { string(ref, $0 as String)?.isEmpty != false }
    }

    /// What the field with the cursor says; nil for a password or when it does not tell.
    static func focusedText(or known: Element? = nil, pid: pid_t? = nil) -> String? {
        if let text = focusedField(pid: pid).flatMap({ readable($0) }) { return text }
        return known?.ref.flatMap { readable($0.element) }
    }

    private static func readable(_ field: AXUIElement) -> String? {
        guard !isSecureField(role: string(field, kAXRoleAttribute as String) ?? "", subrole: string(field, kAXSubroleAttribute as String)) else { return nil }
        return string(field, kAXValueAttribute as String)
    }

    /// The control with the cursor: of `pid`, or of whatever is in front.
    static func focusedField(pid: pid_t? = nil) -> AXUIElement? {
        let system = pid.map(AXUIElementCreateApplication) ?? AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, messagingTimeout)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &value) == .success,
            let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    enum Arrival: Equatable { case whole, changed, part, nothing }

    /// What became of `text` in the field: all of it in one piece, all but in another form or order, only a part, or
    /// nothing. An editor that is as empty as before says nothing: some keep their text elsewhere.
    static func arrived(_ text: String, in field: Element? = nil, before: String, pid: pid_t? = nil) async -> Arrival {
        var now = before, unchanged = 0
        // Typed over the same words, they stand there before the first letter has arrived.
        let stoodThere = isAll(text, of: before)
        let tells = before.contains { !$0.isWhitespace } || ["AXTextField", "AXSearchField", "AXComboBox"].contains(field?.role)
        // A long text comes in for seconds in a slow page: as long as it grows, it is still coming.
        for _ in 0..<600 {
            guard let next = focusedText(or: field, pid: pid) else { return .whole }
            if next != before, stands(text, in: next) == .whole { return .whole }
            unchanged = next == now ? unchanged + 1 : 0
            now = next
            // Chrome tells of a change in a busy page more than a second later.
            if unchanged >= (now == before && (!tells || stoodThere) || stands(text, in: now) == .changed ? 40 : 100) { break }
            try? await Task.sleep(for: .milliseconds(25))
        }
        guard now == before else { return stands(text, in: now) }
        return stoodThere || !tells ? .whole : .nothing
    }

    /// The field said exactly this before anything was typed. "845" in "1845" is not that.
    static func isAll(_ text: String, of field: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines) == field.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// By letters and digits: a field may add spaces or curl the quotes.
    static func stands(_ text: String, in field: String) -> Arrival {
        func plain(_ text: String) -> String { String(text.lowercased().filter { $0.isLetter || $0.isNumber }) }
        let wanted = plain(text), there = plain(field)
        return wanted.isEmpty || there.contains(wanted) ? .whole : there.contains(wanted.suffix(12)) ? .changed : .part
    }

    /// Nothing, or what an editor made of `text`: its beginning is there, and no more than there was to type.
    static func isRemnant(_ field: String, of text: String) -> Bool {
        func plain(_ text: String) -> String { String(text.lowercased().filter { $0.isLetter || $0.isNumber }) }
        let there = plain(field), wanted = plain(text)
        return there.isEmpty || there.hasPrefix(wanted.prefix(12)) && there.count <= wanted.count
    }

    /// Give a slider or stepper a number, and see that it took it.
    static func set(_ number: Double, in control: AXUIElement) -> Bool {
        AXUIElementSetMessagingTimeout(control, messagingTimeout)
        var settable = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(control, kAXValueAttribute as CFString, &settable) == .success, settable.boolValue else { return step(control, to: number) }
        // A field for a number of a page writes down what it gets: "12", not "12.0".
        let whole = Int(exactly: number)
        for value in [whole.map { $0 as CFNumber } ?? number as CFNumber, (whole.map(String.init) ?? "\(number)") as CFString] as [CFTypeRef]
        where AXUIElementSetAttributeValue(control, kAXValueAttribute as CFString, value) == .success {
            for _ in 0..<5 {
                var now: CFTypeRef?
                AXUIElementCopyAttributeValue(control, kAXValueAttribute as CFString, &now)
                if let now = (now as? NSNumber)?.doubleValue ?? (now as? String).flatMap(Double.init), abs(now - number) <= max(1, abs(number) * 0.01) { return true }
                usleep(20_000)
            }
        }
        return step(control, to: number)
    }

    /// The parts of a date or time field of a page, in the order they stand there.
    static func dateParts(_ field: AXUIElement) -> [(part: DateParts.Part, element: AXUIElement)] {
        var found: [AXUIElement] = []
        func walk(_ element: AXUIElement, _ depth: Int) {
            for child in children(element) {
                if string(child, kAXRoleAttribute as String) == kAXIncrementorRole as String { found.append(child) } else if depth < 5 { walk(child, depth + 1) }
            }
        }
        AXUIElementSetMessagingTimeout(field, messagingTimeout)
        walk(field, 0)
        let kinds = DateParts.kinds(of: found.map { part in
            func limit(_ name: CFString) -> Int { (read(part, name as String) as? NSNumber)?.intValue ?? 0 }
            return limit(kAXMinValueAttribute as CFString)...max(limit(kAXMinValueAttribute as CFString), limit(kAXMaxValueAttribute as CFString))
        })
        let hasLimits = found.allSatisfy { part in ((read(part, kAXMaxValueAttribute as String) as? NSNumber)?.doubleValue ?? 0) < 1e9 }
        return zip(kinds, found).compactMap { kind, element in
            (hasLimits ? kind : [kAXDescriptionAttribute, kAXTitleAttribute].lazy.compactMap { string(element, $0 as String) }.compactMap(DateParts.kind(named:)).first).map { ($0, element) }
        }
    }
    static func number(in element: AXUIElement) -> Int? { (read(element, kAXValueAttribute as String) as? NSNumber)?.intValue ?? string(element, kAXValueAttribute as String).flatMap { Int($0) } }
    static func focusPart(_ element: AXUIElement) -> Bool { AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success }

    /// A date picker of an app takes the date itself. nil: it is none.
    static func setDate(_ date: DateParts, in control: AXUIElement) -> Bool? {
        AXUIElementSetMessagingTimeout(control, messagingTimeout)
        guard let now = read(control, kAXValueAttribute as String) as? Date else { return nil }
        // Safari says the date and takes none.
        var settable = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(control, kAXValueAttribute as CFString, &settable) == .success, settable.boolValue else { return nil }
        guard let wanted = date.date(basedOn: now) else { return false }
        AXUIElementSetAttributeValue(control, kAXValueAttribute as CFString, wanted as CFDate)
        for _ in 0..<5 {
            if let now = read(control, kAXValueAttribute as String) as? Date, abs(now.timeIntervalSince(wanted)) < 60 { return true }
            usleep(30_000)
        }
        return false
    }

    /// Chrome lets a slider only go up or down by one of its steps.
    private static func step(_ control: AXUIElement, to number: Double) -> Bool {
        func now() -> Double? {
            var value: CFTypeRef?
            AXUIElementCopyAttributeValue(control, kAXValueAttribute as CFString, &value)
            return (value as? NSNumber)?.doubleValue ?? (value as? String).flatMap(Double.init)
        }
        guard var value = now() else { return false }
        let up = number > value
        for _ in 0..<400 {
            if value == number || (value > number) == up { return abs(value - number) <= max(1, abs(number) * 0.01) }
            guard AXUIElementPerformAction(control, (up ? kAXIncrementAction : kAXDecrementAction) as CFString) == .success else { return false }
            // The page answers in its own time.
            var next = value
            for _ in 0..<25 where next == value {
                usleep(4000)
                next = now() ?? value
            }
            if next == value { return false }
            value = next
        }
        return false
    }

    /// Whether a list says `option` now; nil when it does not say what is chosen.
    static func shows(_ option: String, in list: AXUIElement) -> Bool? {
        AXUIElementSetMessagingTimeout(list, messagingTimeout)
        // By the whole value: "M" stands in "Rozmiar", which is only the name of the list.
        if let now = string(list, kAXValueAttribute as String), !now.isEmpty { return plainBlanks(now).caseInsensitiveCompare(plainBlanks(option)) == .orderedSame }
        return string(list, kAXTitleAttribute as String).flatMap { $0.isEmpty ? nil : $0.localizedCaseInsensitiveContains(option) }
    }

    /// By how many characters another piece of the same length was selected.
    static func shift(of got: String, from wanted: NSRange, in value: NSString) -> Int? {
        guard (got as NSString).length == wanted.length else { return nil }
        return (1...40).lazy.flatMap { [$0, -$0] }.first { off in
            let at = wanted.location + off
            return at >= 0 && at + wanted.length <= value.length && value.substring(with: NSRange(location: at, length: wanted.length)) == got
        }
    }

    /// Select the first `text` in a field; false when the app does not let it.
    static func select(_ text: String, in field: AXUIElement) -> Bool {
        AXUIElementSetMessagingTimeout(field, messagingTimeout)
        guard let value = string(field, kAXValueAttribute as String) else { return false }
        let found = (value as NSString).range(of: text)
        guard found.location != NSNotFound else { return false }
        _ = AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        var at = found.location
        // What is selected counts, not what the app answers: Chrome does it a
        // moment later, and is off by one for each paragraph before.
        for _ in 0..<2 {
            var range = CFRange(location: at, length: found.length)
            guard let wanted = AXValueCreate(.cfRange, &range),
                AXUIElementSetAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, wanted) == .success
            else { return false }
            var got = ""
            for _ in 0..<8 {
                got = string(field, kAXSelectedTextAttribute as String) ?? ""
                if got == text { return true }
                usleep(25_000)
            }
            guard let off = shift(of: got, from: found, in: value as NSString) else { return false }
            at -= off
        }
        return false
    }

    /// True when the field reflects the insertion, or its value is not
    /// readable as a string (nothing to check against). Polls briefly: some
    /// apps apply the change on their next run-loop turn.
    private static func landed(
        _ text: String, in field: AXUIElement, secure: Bool, before: String?, beforeSelected: String?
    ) -> Bool {
        if text.isEmpty { return true }
        // A page's editor can take a moment longer.
        for attempt in 0..<8 {
            if attempt > 0 { usleep(40_000) }
            let current = string(field, kAXValueAttribute as String)
            let afterSelected = (!secure && beforeSelected == text && current == before)
                ? string(field, kAXSelectedTextAttribute as String)
                : nil
            if insertionLanded(
                text: text,
                secure: secure,
                before: before,
                beforeSelected: beforeSelected,
                after: current,
                afterSelected: afterSelected
            ) {
                return true
            }
        }
        return false
    }

    /// Wait until `pid` has an on-screen window, or `limit` seconds pass.
    public static func waitForWindow(pid: pid_t, limit: Double = 1.0, cancelled: () -> Bool = { false }) -> Bool {
        let deadline = Date().addingTimeInterval(limit)
        while Date() < deadline {
            if cancelled() { return false }
            if PirxCore.frontWindowFrame(pid: pid) != nil { return true }
            unminimize(pid: pid)
            Thread.sleep(forTimeInterval: 0.05)
        }
        return PirxCore.frontWindowFrame(pid: pid) != nil
    }

    private static func unminimize(pid: pid_t) {
        guard AXIsProcessTrusted() else { return }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, messagingTimeout)
        var windows: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success,
            let array = windows as? [AXUIElement]
        else { return }
        for window in array {
            AXUIElementSetMessagingTimeout(window, messagingTimeout)
            var minimized: CFTypeRef?
            if AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimized) == .success,
                let flag = minimized as? Bool, flag
            {
                AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            }
        }
    }

    /// The app's element under `point`: one hit test, not a search. A named
    /// element with another label is not the target.
    private static func element(at point: CGPoint, pid: pid_t, label: String?) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, messagingTimeout)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &hit) == .success,
            let hit
        else { return nil }
        if let label, !label.isEmpty {
            let hitLabel = string(hit, kAXTitleAttribute as String)
                ?? string(hit, kAXDescriptionAttribute as String) ?? ""
            if !hitLabel.isEmpty, hitLabel.caseInsensitiveCompare(label) != .orderedSame { return nil }
        }
        return hit
    }

    /// The app whose window lies over `point` when the click is meant for
    /// `pid` (or for `element`, which can belong to a helper of that app); nil
    /// when nothing is in the way. The window list alone would report overlays
    /// that let clicks through, so both it and Accessibility must agree.
    /// `includingMenus` also looks at menus, menu bar popovers and whatever
    /// else lies above ordinary windows.
    static func appCovering(
        _ point: CGPoint, pid: pid_t, element: Element? = nil, ownPid: pid_t, includingMenus: Bool = false
    ) -> (name: String, pid: pid_t)? {
        var allowed: Set<pid_t> = [pid, ownPid]
        var elementPid: pid_t = 0
        if let ref = element?.ref, AXUIElementGetPid(ref.element, &elementPid) == .success { allowed.insert(elementPid) }
        let windows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
        ) as? [[String: Any]] ?? []
        let there = windows.compactMap { window -> WindowOverPoint? in
            guard let layer = window[kCGWindowLayer as String] as? Int,
                let owner = window[kCGWindowOwnerPID as String] as? pid_t, owner != ownPid,
                window[kCGWindowAlpha as String] as? Double ?? 1 > 0,
                let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary), frame.contains(point)
            else { return nil }
            return WindowOverPoint(
                layer: layer, owner: owner, name: window[kCGWindowOwnerName as String] as? String ?? "Another app"
            )
        }
        let top = coveringWindow(there, allowed: allowed, includingMenus: includingMenus) {
            elementOnScreen(at: point).map(owners(of:)) ?? []
        }
        return top.map { ($0.name, $0.owner) }
    }

    struct WindowOverPoint: Equatable {
        var layer: Int, owner: pid_t, name: String
    }

    /// The window in the way among those over a point, front to back. `hit`
    /// gives the processes of what Accessibility finds there: first the
    /// element's own, then that of the window it is in.
    static func coveringWindow(
        _ windows: [WindowOverPoint], allowed: Set<pid_t>, includingMenus: Bool, hit: () -> [pid_t]
    ) -> WindowOverPoint? {
        // From layer 20 on are the Dock, the menu bar and menus.
        let ordinary = windows.first { (0..<20).contains($0.layer) }.flatMap { allowed.contains($0.owner) ? nil : $0 }
        let above = includingMenus ? windows.filter { $0.layer >= 20 && !allowed.contains($0.owner) } : []
        guard ordinary != nil || !above.isEmpty else { return nil }
        let owners = hit()
        guard let element = owners.first, !allowed.contains(element) else { return nil }
        // The Dock has a clear window over the whole screen, and the mouse
        // pointer is one too: up there only the window that would get the
        // click counts.
        return above.first { owners.contains($0.owner) } ?? ordinary
    }

    /// The process of an element, and of its window: a web page belongs to a
    /// helper of the app that shows it.
    private static func owners(of element: AXUIElement) -> [pid_t] {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return [] }
        AXUIElementSetMessagingTimeout(element, messagingTimeout)
        var window: CFTypeRef?, windowPid: pid_t = 0
        guard AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &window) == .success,
            let window, CFGetTypeID(window) == AXUIElementGetTypeID(),
            AXUIElementGetPid(window as! AXUIElement, &windowPid) == .success
        else { return [pid] }
        return [pid, windowPid]
    }

    /// The control the user clicked at `point`, and the process it belongs to;
    /// nil for text fields, plain areas and Pirx's own windows.
    static func clickedControl(at point: CGPoint, ownPid: pid_t) -> (name: String, pid: pid_t)? {
        guard let element = clickedElement(at: point, ownPid: ownPid), let ref = element.ref else { return nil }
        var pid: pid_t = 0
        return AXUIElementGetPid(ref.element, &pid) == .success ? (element.label, pid) : nil
    }

    /// `app`: asked in that one, which can lie behind the one the person is in.
    static func clickedElement(at point: CGPoint, ownPid: pid_t, in app: pid_t? = nil) -> Element? {
        guard AXIsProcessTrusted(), var element = elementOnScreen(at: point, in: app) else { return nil }
        // Another window of the same app lies over the one of the work, and the click goes below it: what is there counts.
        if let app, let window = workingWindow(of: app), !isIn(window, element), let page = page(in: window.element) {
            var left = 3000
            guard let below = topmost(in: page, at: point, left: &left, depth: 0) else { return nil }
            element = below
        }
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success, pid != ownPid else { return nil }
        for _ in 0..<3 {
            AXUIElementSetMessagingTimeout(element, messagingTimeout)
            if let role = string(element, kAXRoleAttribute as String), clickableRoles.contains(role),
                let label = [kAXTitleAttribute, kAXDescriptionAttribute]
                    .compactMap({ string(element, $0 as String) }).first(where: { !$0.isEmpty }) {
                return Element(
                    id: "", role: role, label: String(label.prefix(labelMaxChars)), x: point.x, y: point.y, width: 0, height: 0, enabled: true, ref: AXRef(element)
                )
            }
            var parent: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parent) == .success,
                let parent, CFGetTypeID(parent) == AXUIElementGetTypeID()
            else { return nil }
            element = parent as! AXUIElement
        }
        return nil
    }

    /// Whether a control of process `owner` is one of the app `pid`, or of the
    /// helper process `element` belongs to, as on a web page.
    static func belongs(_ owner: pid_t, to pid: pid_t, or element: Element) -> Bool {
        if owner == pid { return true }
        var elementPid: pid_t = 0
        guard let ref = element.ref, AXUIElementGetPid(ref.element, &elementPid) == .success else { return false }
        return owner == elementPid
    }

    /// The name of a button or another control on top of `field` at `point`:
    /// pressing the mouse there would not reach the field. With the process it
    /// belongs to, as a menu or a popover can be another app's; `pid` for one
    /// from the same helper process as the field.
    static func controlOver(_ field: Element, at point: CGPoint, pid: pid_t, behind window: AXRef? = nil) -> (name: String, pid: pid_t)? {
        guard var element = elementOnScreen(at: point, in: window == nil ? nil : pid) else {
            return field.role == PLACE_ROLE ? ("a place nothing is known of", pid) : nil
        }
        // Behind, another window of the app can lie over that place, and nothing goes there.
        if let window, !isIn(window, element) { return nil }
        // The tabs and the address of a browser do not say what they are, and only the page is for drawing.
        if field.role == PLACE_ROLE, PirxCore.isBrowserApp(NSRunningApplication(processIdentifier: pid)?.localizedName), string(element, kAXRoleAttribute as String) != "AXWebArea", !isInWebPage(element) { return ("the bar of the browser", pid) }
        let area = field.width * field.height
        for level in 0..<4 {
            if let ref = field.ref, CFEqual(ref.element, element) { return nil }
            let role = string(element, kAXRoleAttribute as String) ?? ""
            let name = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap { string(element, $0 as String) }.first { !$0.isEmpty }
            let isPressed = level == 0 ? clickableRoles.contains(role) : pressableRoles.contains(role)
            // The bar of a window moves it, and that of a browser its tabs.
            let isBar = field.role == PLACE_ROLE && (["AXToolbar", "AXTabGroup"].contains(role) || role == "AXWindow" && level == 0 && point.y < field.y + 40)
            // A page can make a button of any text.
            // Not the whole page: somewhere it may well say "Buy".
            let isPart = role == "AXStaticText" || level == 0 && frame(of: AXRef(element)).map { $0.width * $0.height < area / 2 } ?? true
            let risky = isPart ? words(in: element, depth: 2).first { $0.count < 60 && (PirxCore.costsMoneyOrAccount($0) || PirxCore.needsConfirmation(task: "", label: $0)) } : nil
            if isPressed || isBar || risky != nil {
                var owner: pid_t = 0, fieldPid: pid_t = 0
                guard AXUIElementGetPid(element, &owner) == .success else { return ("another control", 0) }
                if let ref = field.ref, AXUIElementGetPid(ref.element, &fieldPid) == .success, owner == fieldPid { owner = pid }
                return (risky ?? name ?? "another control", owner)
            }
            var parent: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parent) == .success, let parent, CFGetTypeID(parent) == AXUIElementGetTypeID() else { return nil }
            element = parent as! AXUIElement
        }
        return nil
    }

    /// The texts on it: a page puts them inside of what it wants pressed.
    static func words(in element: AXUIElement, depth: Int) -> [String] {
        if string(element, kAXRoleAttribute as String) == "AXStaticText" { return [kAXValueAttribute, kAXTitleAttribute].compactMap { string(element, $0 as String) } }
        var children: CFTypeRef?
        guard depth > 0, AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .success else { return [] }
        return (children as? [AXUIElement] ?? []).prefix(12).flatMap { words(in: $0, depth: depth - 1) }
    }

    /// What a press on its text or picture presses, too.
    private static let pressableRoles: Set<String> = ["AXButton", "AXLink", "AXMenuItem", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton"]

    private static func isIn(_ window: AXRef, _ element: AXUIElement) -> Bool {
        var its: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &its) == .success && its.map { CFEqual($0, window.element) } == true
    }

    private static let clickableRoles: Set<String> = [
        "AXButton", "AXLink", "AXMenuItem", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton",
        "AXDisclosureTriangle", "AXCell", "AXRow", "AXTab",
    ]

    private static func elementOnScreen(at point: CGPoint, in pid: pid_t? = nil) -> AXUIElement? {
        let everything = pid.map(AXUIElementCreateApplication) ?? AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(everything, messagingTimeout)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(everything, Float(point.x), Float(point.y), &hit) == .success
        else { return nil }
        return hit
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
            let value, CFGetTypeID(value) == CFStringGetTypeID()
        else { return nil }
        return (value as! CFString) as String
    }
}
