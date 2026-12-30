import AppKit
import ApplicationServices

/// The site shown in the front window of `pid`, such as "mail.google.com"; nil
/// without a page. Only its host: the rest of an address can say private things.
public func pageHost(pid: pid_t) -> String? { workingWindow(of: pid).flatMap(pageHost(in:)) }

/// The window of the app that gets its clicks and keys.
public func focusedWindow(of pid: pid_t) -> AXRef? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    let named = ["AXFocusedWindow", "AXMainWindow"].lazy.compactMap { axCopyAttribute(app, $0).0.flatMap(axElement(of:)) }.first { !SystemPrompts.owns($0) }
    if let named, let browser = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier, WebAccessibility.chromiumBrowsers.contains(where: { browser.lowercased().hasPrefix($0.lowercased()) }),
        isPermissionBubble(named), let main = axCopyAttribute(app, "AXMainWindow").0.flatMap(axElement(of:)) { return AXRef(main) }
    return named.map { AXRef($0) }
}

/// "This site wants to show notifications", from a browser: it takes the focus, but the page goes on without an answer, and that is
/// the person's to give. Keys go to the page meanwhile, not to the bubble (tried with Return, space, Tab and Esc). A message of the page itself, which holds it up, is a plain dialog.
private func isPermissionBubble(_ window: AXUIElement) -> Bool {
    guard cfToString(axCopyAttribute(window, "AXSubrole").0) == "AXUnknown", let first = axCopyAttribute(window, "AXChildren").0.map(cfArrayElements)?.first.flatMap(axElement(of:)) else { return false }
    return cfToString(axCopyAttribute(first, "AXSubrole").0) == "AXApplicationAlertDialog"
}

private let kept = NSLock()
nonisolated(unsafe) private var keptWindow: (pid: pid_t, window: AXRef)?

/// Work goes on in this window, whichever one the person turns to.
public func keepWindow(_ window: AXRef?, pid: pid_t) { kept.withLock { keptWindow = window.map { (pid, $0) } } }

/// The window to read and to act in: the kept one while it is there, else the one with the focus.
public func workingWindow(of pid: pid_t) -> AXRef? {
    if let mine = kept.withLock({ keptWindow }), mine.pid == pid, axCopyAttribute(mine.window.element, "AXRole").0 != nil { return mine.window }
    return focusedWindow(of: pid)
}

/// The number the window server knows a window by. No public call gives it.
private let numberOfWindow: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError)? =
    dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow").map { unsafeBitCast($0, to: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError).self) }

public func windowNumber(_ window: AXRef) -> Int? {
    var number: CGWindowID = 0
    return numberOfWindow?(window.element, &number) == .success && number != 0 ? Int(number) : nil
}

/// Of an app with a kept window: its number, and those of the windows that are the person's. Menus, sheets and
/// bubbles are in neither.
public func keptWindowNumbers(pid: pid_t) -> (mine: Int, theirs: Set<Int>)? {
    guard let mine = kept.withLock({ keptWindow }), mine.pid == pid, let number = windowNumber(mine.window) else { return nil }
    return (number, Set(windows(of: pid).compactMap(windowNumber)).subtracting([number]))
}

/// Whether a window of the person in the same app lies over the kept one at `point`.
public func theirWindowCovers(_ point: CGPoint, pid: pid_t) -> Bool {
    guard let numbers = keptWindowNumbers(pid: pid) else { return false }
    let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    let top = all.first { row in
        guard row[kCGWindowOwnerPID as String] as? pid_t == pid, let bounds = row[kCGWindowBounds as String] as? NSDictionary,
            let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return false }
        return frame.contains(point)
    }
    return (top?[kCGWindowNumber as String] as? Int).map(numbers.theirs.contains) ?? false
}

public func windows(of pid: pid_t) -> [AXRef] {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    return axCopyAttribute(app, "AXWindows").0.map(cfArrayElements)?.compactMap(axElement(of:)).filter { !SystemPrompts.owns($0) }.map { AXRef($0) } ?? []
}

public func windowTitle(_ window: AXRef) -> String { cfToString(axCopyAttribute(window.element, "AXTitle").0) ?? "" }

/// The site a window shows, as `pageHost(pid:)`.
public func pageHost(in window: AXRef) -> String? {
    guard let url = pageURL(in: window), ["http", "https"].contains(url.scheme), let host = url.host()?.lowercased() else { return nil }
    return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
}

/// The address of the page a window shows.
public func pageURL(in window: AXRef) -> URL? {
    var level = [window.element], seen = 0
    while !level.isEmpty, seen < 400 {
        var next: [AXUIElement] = []
        for element in level {
            seen += 1
            let attrs = axCopyAttributes(element, ["AXRole", "AXChildren", "AXURL"])
            if cfToString(attrs["AXRole"]) == "AXWebArea" {
                return attrs["AXURL"].flatMap { $0 as? URL ?? cfToString($0).flatMap { URL(string: $0) } }
            }
            next += attrs["AXChildren"].map(cfArrayElements)?.compactMap(axElement(of:)) ?? []
        }
        level = next
    }
    return nil
}

/// The address of the page a control is in: of its own frame, when the page has several.
public func pageAddress(around ref: AXRef) -> URL? {
    var around: AXUIElement? = ref.element
    for _ in 0..<120 {
        guard let now = around else { return nil }
        let attrs = axCopyAttributes(now, ["AXRole", "AXParent", "AXURL"])
        if cfToString(attrs["AXRole"]) == "AXWebArea" { return attrs["AXURL"].flatMap { $0 as? URL ?? cfToString($0).flatMap { URL(string: $0) } } }
        around = attrs["AXParent"].flatMap(axElement(of:))
    }
    return nil
}

/// The menu commands that have a shortcut: "Plik > Nowy (cmd+n)".
public func menuShortcuts(pid: pid_t, limit: Int = 150) -> [String] {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    guard let bar = axCopyAttribute(app, "AXMenuBar").0.flatMap(axElement(of:)) else { return [] }
    var found: [String] = []
    func walk(_ element: AXUIElement, _ path: [String], _ depth: Int) {
        guard depth < 6, found.count < limit else { return }
        for child in axCopyAttribute(element, "AXChildren").0.map(cfArrayElements)?.compactMap(axElement(of:)) ?? [] {
            let attrs = axCopyAttributes(child, ["AXRole", "AXTitle", "AXMenuItemCmdChar", "AXMenuItemCmdModifiers"])
            let title = cfToString(attrs["AXTitle"]) ?? ""
            // The Apple menu is the same everywhere.
            if depth == 0, title == "Apple" { continue }
            if let key = cfToString(attrs["AXMenuItemCmdChar"]), !key.isEmpty, !title.isEmpty, found.count < limit {
                let bits = (attrs["AXMenuItemCmdModifiers"] as? NSNumber)?.intValue ?? 0
                let held = [(bits & 8 == 0, "cmd"), (bits & 1 != 0, "shift"), (bits & 2 != 0, "option"), (bits & 4 != 0, "ctrl")].filter(\.0).map(\.1)
                found.append((path + [title]).joined(separator: " > ") + " (" + (held + [key.lowercased()]).joined(separator: "+") + ")")
            }
            walk(child, title.isEmpty ? path : path + [title], depth + 1)
        }
    }
    walk(bar, [], 0)
    return found
}

/// The menu command with that shortcut. An app behind another one does not
/// look into its menus for a key, but the command can be pressed all the same.
public func menuCommand(for combo: KeyCombo, pid: pid_t, evenUnavailable: Bool = false) -> AXRef? {
    guard combo.modifiers.contains("command") || combo.modifiers.contains("control") else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    guard let bar = axCopyAttribute(app, "AXMenuBar").0.flatMap(axElement(of:)) else { return nil }
    let wanted = (combo.modifiers.contains("shift") ? 1 : 0) | (combo.modifiers.contains("option") ? 2 : 0)
        | (combo.modifiers.contains("control") ? 4 : 0) | (combo.modifiers.contains("command") ? 0 : 8)
    let deadline = WebAccessibility.nowMs() + 600
    var level = [bar]
    for _ in 0..<7 {
        var next: [AXUIElement] = []
        for element in level {
            guard WebAccessibility.nowMs() < deadline else { return nil }
            for child in axCopyAttribute(element, "AXChildren").0.map(cfArrayElements)?.compactMap(axElement(of:)) ?? [] {
                let said = axCopyAttributes(child, ["AXMenuItemCmdChar", "AXMenuItemCmdModifiers", "AXEnabled"])
                if let key = cfToString(said["AXMenuItemCmdChar"]), key.lowercased() == combo.key.lowercased(),
                    (said["AXMenuItemCmdModifiers"] as? NSNumber)?.intValue ?? 0 == wanted, evenUnavailable || cfToBool(said["AXEnabled"]) != false { return AXRef(child) }
                next.append(child)
            }
        }
        level = next
    }
    return nil
}

extension AXRef {
    /// False once the app has thrown the control away.
    public var isAlive: Bool {
        var role: CFTypeRef?, pid: pid_t = 0
        switch AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) {
        case .success: return true
        case .invalidUIElement: return false
        default:
            // Safari says the same of a control that is gone as an app that is
            // busy. One that answers for itself is not busy.
            guard AXUIElementGetPid(element, &pid) == .success else { return false }
            return AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXRoleAttribute as CFString, &role) != .success
        }
    }

    /// Part of a row of a list or table.
    public var isInRow: Bool {
        var around = axCopyAttribute(element, "AXParent").0.flatMap(axElement(of:))
        for _ in 0..<6 {
            guard let now = around else { return false }
            if ["AXRow", "AXCell"].contains(cfToString(axCopyAttribute(now, "AXRole").0) ?? "") { return true }
            around = axCopyAttribute(now, "AXParent").0.flatMap(axElement(of:))
        }
        return false
    }
}

/// Ask an app that hides its page until somebody wants it (Obsidian, Slack,
/// Chrome) for it, ahead of the request: it takes such an app two seconds.
public func wakePage(pid: pid_t) { _ = WebAccessibility.shared.wake(pid: pid) }
