import AppKit
import ApplicationServices

// ---------------------------------------------------------------------------
// WindowText: what an app's window says, for a coding agent that asked
//
// The walk of the screen lists controls. This reads the words between them
// and what is in the fields, and puts both in the order of the window, so that
// a price stands next to the thing it belongs to. Passwords are never read.
// ---------------------------------------------------------------------------

/// Visible text without a control of its own: a place to click or drag.
public let PLACE_ROLE = "Place"

/// One line of a window as an agent reads it.
public enum WindowItem: Sendable {
    /// `at`: where it stands, when that was read.
    case text(String, at: CGRect? = nil)
    /// `value` is what is in a field.
    case control(Element, value: String? = nil)
}

public struct WindowReading: Sendable {
    public var items: [WindowItem]
    /// The window has more than was read: it is very long, or its app slow.
    public var isPartial: Bool
    /// Which items begin a row of a table or list: without them a button
    /// could as well belong to the row above it.
    public var rowStarts: Set<Int>
    /// The buttons of the browser around a page, its bookmarks and tabs. None when the window shows no page.
    public var aroundPage: Set<Int> = []

    /// The page alone, with its address: a browser has more buttons and bookmarks than most pages have to say.
    func pageOnly(withAddress: Bool = true) -> WindowReading {
        guard !aroundPage.isEmpty else { return self }
        var kept = WindowReading(items: [], isPartial: isPartial)
        for (index, item) in items.enumerated() {
            if rowStarts.contains(index) { kept.rowStarts.insert(kept.items.count) }
            if !aroundPage.contains(index) { kept.items.append(item) } else if withAddress, case .control(let element, _) = item, fieldRoles.contains(element.role) { kept.items.append(item) }
        }
        return kept
    }

    public init(items: [WindowItem], isPartial: Bool = false, rowStarts: Set<Int> = []) {
        self.items = items
        self.isPartial = isPartial
        self.rowStarts = rowStarts
    }
}

public let fieldRoles: Set<String> = ["AXTextArea", "AXTextField", "AXComboBox"]
/// Longer than this, what is in a field is a text of its own.
private let maxInlineValue = 200

/// The front window of `pid`, top to bottom: the controls of `elements` with
/// the text around them, up to `limit` characters of it. Stops after
/// `budgetMs` in a slow app; controls it did not come to are at the end.
/// `wholeLists` also reads the rows of a table or list that are scrolled out of view.
public func readWindow(
    pid: pid_t, elements: [Element], limit: Int = 20_000, budgetMs: Double = 1200, wholeLists: Bool = false
) -> WindowReading {
    var byHash: [CFHashCode: [Int]] = [:]
    for (index, element) in elements.enumerated() {
        if let ref = element.ref { byHash[CFHash(ref.element), default: []].append(index) }
    }
    var placed: Set<Int> = []
    var items: [WindowItem] = []
    var rowStarts: Set<Int> = []
    var isPartial = elements.count >= maxElements

    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    let window = workingWindow(of: pid)?.element
    let frame: CGRect? = window.flatMap { window in
        let attrs = axCopyAttributes(window, ["AXPosition", "AXSize"])
        guard let position = axPoint(attrs["AXPosition"]), let size = axSize(attrs["AXSize"]) else { return nil }
        return CGRect(x: position.0, y: position.1, width: size.0, height: size.1)
    }
    let deadline = DispatchTime.now().uptimeNanoseconds + UInt64(budgetMs * 1_000_000)
    var length = 0
    var aroundPage: Set<Int> = []
    /// With each element, the name of the control it is in.
    var pending: [(element: AXUIElement, inside: String, isBelow: Bool, isAround: Bool?)] = window.map { [($0, "", false, nil)] } ?? []
    /// Groups with a name of their own: how many parts are still to be read when all in them has been, and where they began.
    var named: [(left: Int, name: String, first: Int, isAround: Bool)] = []
    /// "Was 643 zł, now 578 zł" can stand in the name of a group alone, while the page hides the numbers it draws from every reader.
    func endGroups() {
        while let group = named.last, pending.count <= group.left {
            named.removeLast()
            let said = Set(items[group.first...].flatMap { item in
                switch item {
                case .text(let text, _): words(text)
                case .control(let element, let value): words(element.label) + words(value ?? "")
                }
            })
            guard !Set(words(group.name)).isSubset(of: said) else { continue }
            if group.isAround { aroundPage.insert(items.count) }
            items.append(.text(group.name))
            length += group.name.count + 1
        }
    }
    var hasPage = false
    while let (element, inside, wasBelow, wasAround) = pending.popLast() {
        guard length < limit, DispatchTime.now().uptimeNanoseconds < deadline else {
            isPartial = true
            break
        }
        // Itself taken out already: a group is over when no more than what was there before it is left.
        defer { endGroups() }
        let attrs = axCopyAttributes(element, ["AXRole", "AXSubrole", "AXValue", "AXVisibleRows", "AXChildren", "AXPosition", "AXSize", "AXDescription"])
        let role = cfToString(attrs["AXRole"]) ?? ""
        if role == "AXRow" { rowStarts.insert(items.count) }
        if role == "AXWebArea" { hasPage = true }
        // A page can have toolbars and tabs too: those are its own.
        let isAround = wasAround ?? (["AXWebArea", "AXSheet", "AXPopover", "AXDialog"].contains(role) || cfToString(attrs["AXSubrole"]) == "AXDialog" ? false : nil), first = items.count
        defer { if isAround != false { aroundPage.formUnion(first..<items.count) } }
        let isBelow = isOutside(attrs, of: frame, inPage: hasPage) ?? wasBelow
        let secure = isSecureField(role: role, subrole: cfToString(attrs["AXSubrole"]))
        let index = byHash[CFHash(element)]?.first { elements[$0].ref.map { CFEqual($0.element, element) } ?? false }
        let isField = fieldRoles.contains(role)
        var text = ""
        if !secure, isField || role == "AXStaticText" {
            text = (cfToString(attrs["AXValue"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var name = inside, date: String?
        if ["AXDateField", "AXTimeField"].contains(role), index != nil {
            // Day, month, year and a calendar button are one field, which `set` fills in one go.
            let parts = dateParts(of: element)
            date = parts.said
            for part in parts.controls { byHash[CFHash(part)]?.filter { elements[$0].ref.map { CFEqual($0.element, part) } ?? false }.forEach { placed.insert($0) } }
        }
        if let index, placed.insert(index).inserted {
            let control = elements[index]
            name = control.label
            // A field without a name is called by what is in it.
            // What a list of choices or a date says now is its value too, when it is not its name already.
            let chosen = ["AXPopUpButton", "AXDateField", "AXTimeField", "AXDateTimeArea"].contains(role) ? cfToString(attrs["AXValue"]).flatMap { $0.isEmpty || control.label.contains(cleanLabel($0)) ? nil : $0 } : nil
            let value = isField && !text.isEmpty && cleanLabel(text) != control.label ? text : date ?? chosen
            let isShort = value.map { $0.count <= maxInlineValue && !$0.contains(where: \.isNewline) } ?? true
            items.append(.control(control, value: isShort ? value : nil))
            if isShort { text = "" }
        }
        // The walk of the screen leaves out what has no name, such as the page
        // of an empty note. An agent has to be able to write there.
        if index == nil, isField || secure, var field = unnamedField(element, role: secure ? SECURE_TEXT_ROLE : role) {
            field.id = "unnamed \(items.count)"
            items.append(.control(field))
        }
        // Out of view, so the walk of the screen has no button of this row. Without
        // it a page reads as if a row further down had none.
        if index == nil, listedRoles.contains(role), wholeLists || isBelow, let raw = readElement(element, isFlat: isBelow) {
            var control = Element(
                id: "", role: raw.role, label: raw.label, x: raw.position?.x ?? 0, y: raw.position?.y ?? 0, width: raw.size?.width ?? 0,
                height: raw.size?.height ?? 0, enabled: raw.enabled ?? true, ref: AXRef(element)
            )
            (control.on, control.isPointed) = (raw.on, true)
            name = raw.label
            items.append(.control(control))
        }
        // The words on a button are its name already.
        if !text.isEmpty, isField || !name.contains(cleanLabel(text)) {
            if text.count > limit - length { isPartial = true }
            var place: CGRect?
            if let position = axPoint(attrs["AXPosition"]), let size = axSize(attrs["AXSize"]) {
                place = CGRect(x: position.0, y: position.1, width: size.0, height: size.1)
            }
            items.append(.text(String(text.prefix(limit - length)), at: place))
            length += text.count + 1
        }
        if secure || isField || date != nil || role == "AXStaticText" { continue }
        if index == nil, let own = cfToString(attrs["AXDescription"]).map(cleanLabel), own.count > 1, !inside.contains(own), namesItself(role, subrole: cfToString(attrs["AXSubrole"]), own) {
            named.append((pending.count, own, items.count, isAround != false))
        }
        // Of a long list only what shows, and that there is more.
        var children = attrs["AXVisibleRows"].map(cfArrayElements).flatMap { $0.isEmpty ? nil : $0 }
            ?? attrs["AXChildren"].map(cfArrayElements) ?? []
        if attrs["AXVisibleRows"] != nil, let all = axCopyAttribute(element, "AXRows").0.map(cfArrayElements), all.count > children.count {
            if wholeLists {
                children = Array(all.prefix(1000))
            } else {
                items.append(.text("[This list has \(all.count) rows; the \(children.count) in view follow. Call look with `all` to read the others.]"))
            }
        }
        pending += children.compactMap(axElement(of:)).reversed().map { ($0, name, isBelow, isAround) }
    }
    items += elements.indices.filter { !placed.contains($0) }.map { .control(elements[$0]) }
    var reading = WindowReading(items: items, isPartial: isPartial, rowStarts: rowStarts)
    if hasPage, isBrowserApp(NSRunningApplication(processIdentifier: pid)?.localizedName) { reading.aroundPage = aroundPage }
    return reading
}

/// What a date field of a page says now, "21.01.2027", from its parts; nil when it has none, or is empty as a whole.
private func dateParts(of field: AXUIElement) -> (said: String?, controls: [AXUIElement]) {
    var said = "", isFilled = false, controls: [AXUIElement] = [], pending = [field], reads = 0
    while let element = pending.popLast(), reads < 40 {
        reads += 1
        let attrs = axCopyAttributes(element, ["AXRole", "AXValue", "AXValueDescription", "AXChildren"])
        switch cfToString(attrs["AXRole"]) ?? "" {
        case "AXIncrementor":
            let part = cfToString(attrs["AXValueDescription"]) ?? ""
            if part.isEmpty || part == "0" { said += "_" } else { (said, isFilled) = (said + part, true) }
            controls.append(element)
        case "AXStaticText": said += cfToString(attrs["AXValue"]) ?? ""
        default:
            if !CFEqual(element, field) { controls.append(element) }
            pending += (attrs["AXChildren"].map(cfArrayElements)?.compactMap(axElement(of:)) ?? []).reversed()
        }
    }
    guard controls.contains(where: { cfToString(axCopyAttribute($0, "AXRole").0) == "AXIncrementor" }) else { return (nil, []) }
    return (isFilled ? said.trimmingCharacters(in: .whitespaces) : "", controls)
}

/// A group that has a name for what it shows. The parts of a page have names too, but those say only what the part is for; of
/// pictures those with a number: a rating, a price.
private func namesItself(_ role: String, subrole: String?, _ name: String) -> Bool {
    switch role {
    case "AXGroup": subrole == "AXApplicationGroup" || subrole == nil && name.contains(where: \.isNumber)
    case "AXImage": name.count <= 80 && name.contains(where: \.isNumber) && !name.contains { "./_".contains($0) && name.hasSuffix("g") }
    default: false
    }
}

/// The window `readWindow` reads. The first one in the window list can be a
/// tooltip.
public func workingWindowFrame(pid: pid_t) -> CGRect? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, axMessagingTimeout)
    let window = workingWindow(of: pid)?.element
    guard let attrs = window.map({ axCopyAttributes($0, ["AXPosition", "AXSize"]) }),
        let position = axPoint(attrs["AXPosition"]), let size = axSize(attrs["AXSize"])
    else { return frontWindowFrame(pid: pid) }
    return CGRect(x: position.0, y: position.1, width: size.0, height: size.1)
}

/// A field the walk of the screen did not list.
private func unnamedField(_ ref: AXUIElement, role: String) -> Element? {
    let attrs = axCopyAttributes(ref, ["AXPosition", "AXSize", "AXEnabled"])
    guard let position = axPoint(attrs["AXPosition"]), let size = axSize(attrs["AXSize"]), size.0 >= 4, size.1 >= 4
    else { return nil }
    var field = Element(
        id: "", role: role, label: "unnamed", x: position.0, y: position.1, width: size.0, height: size.1,
        enabled: (attrs["AXEnabled"] as? Bool) ?? true, ref: AXRef(ref)
    )
    field.isPointed = true
    // What shows of it is what its scrolled area shows.
    var parent = axCopyAttribute(ref, "AXParent").0.flatMap(axElement(of:))
    for _ in 0..<6 {
        guard let around = parent else { break }
        if cfToString(axCopyAttribute(around, "AXRole").0) == "AXScrollArea" {
            let frame = axCopyAttributes(around, ["AXPosition", "AXSize"])
            if let position = axPoint(frame["AXPosition"]), let size = axSize(frame["AXSize"]) {
                field.area = ScrollArea(
                    x: position.0, y: position.1, width: size.0, height: size.1, above: false, below: false
                )
            }
            break
        }
        parent = axCopyAttribute(around, "AXParent").0.flatMap(axElement(of:))
    }
    return field
}

/// Its place on the page is above or below what the window shows; nil when it
/// has no height: Chrome gives none to what is in a row that is out of view.
private func isOutside(_ attrs: [String: CFTypeRef], of frame: CGRect?, inPage: Bool) -> Bool? {
    guard let frame, let position = axPoint(attrs["AXPosition"]), let size = axSize(attrs["AXSize"]) else { return nil }
    // Chrome cuts what is below the view down to a line at its edge. A dot is a link for screen readers alone.
    guard size.1 >= 4 else { return inPage && size.0 >= 4 ? true : nil }
    let middle = CGPoint(x: position.0 + size.0 / 2, y: position.1 + size.1 / 2)
    if middle.y > frame.maxY || middle.y < frame.minY { return true }
    // The window of a session mostly hangs over the edge of the screen: what is in there is out of view as well.
    return frame.contains(middle) && !displays().contains { $0.contains(middle) }
}

private func displays() -> [CGRect] {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
    CGGetActiveDisplayList(16, &ids, &count)
    return ids.prefix(Int(count)).map(CGDisplayBounds)
}

private let listedRoles: Set<String> = ["AXButton", "AXLink", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton"]

/// The same control as it is now, for one the walk of the screen leaves out;
/// nil when it is gone or is called something else.
public func currentListed(_ control: Element) -> Element? {
    guard let ref = control.ref?.element, let raw = readElement(ref, isFlat: true), raw.role == control.role, raw.label == control.label else { return nil }
    var now = control
    (now.x, now.y, now.width, now.height) = (raw.position?.x ?? 0, raw.position?.y ?? 0, raw.size?.width ?? 0, raw.size?.height ?? 0)
    (now.on, now.enabled) = (raw.on, raw.enabled ?? true)
    return now
}

/// The controls of a list that are scrolled out of view: the walk of the screen
/// leaves them out.
public func listedControls(pid: pid_t, elements: [Element]) -> [Element] {
    readWindow(pid: pid, elements: elements, limit: 60_000, budgetMs: 700, wholeLists: true).items.compactMap {
        if case .control(let element, _) = $0, element.isPointed, listedRoles.contains(element.role) { element } else { nil }
    }
}

/// The same field as it is now; nil when it is gone.
public func currentUnnamedField(_ field: Element) -> Element? {
    guard let ref = field.ref?.element else { return nil }
    let attrs = axCopyAttributes(ref, ["AXRole", "AXSubrole"])
    guard let role = cfToString(attrs["AXRole"]) else { return nil }
    let secure = isSecureField(role: role, subrole: cfToString(attrs["AXSubrole"]))
    guard (secure ? SECURE_TEXT_ROLE : role) == field.role else { return nil }
    return unnamedField(ref, role: field.role)
}

/// Apps a coding agent must not work through Pirx: a terminal or a script
/// editor would let it run what its own sandbox forbids. In a code editor it
/// asks for each step instead: see `runsCode`. In System Settings the pane
/// decides: see `SettingsPane`.
public func isOffLimitsForAgents(name: String?, bundleId: String?) -> Bool {
    if isTerminalApp(name, bundleId: bundleId) || keepsSecrets(name: name, bundleId: bundleId)
        || SystemPrompts.owns(bundleId: bundleId, name: name) { return true }
    let id = bundleId?.lowercased() ?? "", name = name?.lowercased() ?? ""
    return ["com.apple.scripteditor2", "com.apple.automator", "com.apple.shortcuts",
        "com.mitchellh.ghostty", "com.github.wez.wezterm", "co.zeit.hyper", "org.tabby"].contains(id)
        || ["ghostty", "wezterm", "hyper", "tabby", "script editor", "automator", "shortcuts",
            "edytor skryptów", "skróty"]
            .contains(name)
}

/// Password managers: nothing in them is read for an agent.
public func keepsSecrets(name: String?, bundleId: String?) -> Bool {
    let id = bundleId?.lowercased() ?? "", name = name?.lowercased() ?? ""
    return [
        "com.apple.passwords", "com.apple.keychainaccess",
        "com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop",
        "org.keepassxc.keepassxc", "me.proton.pass.electron",
        "com.markmcguill.strongbox",
    ].contains(id)
        || id.hasPrefix("com.markmcguill.strongbox.")
        || ["1password", "bitwarden", "keychain", "passwords", "lastpass", "dashlane", "keepass", "enpass",
            "proton pass", "strongbox", "hasła", "pęku kluczy"]
            .contains { name.contains($0) }
}

/// What only holds other controls: its name says little, and it does nothing.
private let containerRoles: Set<String> = [
    "AXMenuBarItem", "AXMenuBar", "AXWindow", "AXWebArea", "AXList", "AXToolbar", "AXTable", "AXOutline",
    "AXScrollArea", "AXSplitGroup", "AXTabGroup", "AXOpaqueProviderGroup",
]
/// How much an agent gets in one answer.
private let maxListing = 12_000
/// And of a search: what is looked for is among the first hits, or the words were too common.
private let maxFound = 5000
/// With whole lists, that is what was asked for.
private let maxWholeListing = 40_000

/// What an agent calls a control: `[e12] `, or nothing without an id.
private func tag(_ id: String?) -> String { id.map { "[\($0)] " } ?? "" }

/// Stands before each row of a table or list.
public let ROW_LINE = "\u{2014}"

private func linkTarget(_ link: Element) -> String? {
    guard let value = link.ref.flatMap({ axCopyAttribute($0.element, "AXURL").0 }), let url = value as? URL ?? cfToString(value).flatMap({ URL(string: $0) }), url.scheme?.hasPrefix("http") == true else { return nil }
    return String(url.absoluteString.prefix(200))
}

/// Without the site, and only when it says something at a glance: "/edit?id=7".
func shortTarget(_ address: String) -> String? {
    guard let parts = URLComponents(string: address), !parts.percentEncodedPath.isEmpty else { return nil }
    let short = parts.percentEncodedPath + (parts.percentEncodedQuery.map { "?" + $0 } ?? "")
    return short.count > 1 && short.count <= 60 ? short : nil
}

/// The window as lines: controls start with a dash, the rest is text.
/// `textId` names a short text, so that it can be clicked or dragged too.
public func listingLines(
    _ items: [WindowItem], frame: CGRect? = nil, id: (Element) -> String? = { _ in nil }, textId: ((String, CGRect) -> String)? = nil,
    rowStarts: Set<Int> = []
) -> [String] {
    var lines: [String] = []
    /// Lines of the longest row: rows of one line speak for themselves.
    var longestRow = 0, rowBegan: Int?
    // A name is often there twice: as the control, its heading and its text.
    var last = ""
    /// The line of a heading a control of the same name would repeat.
    var heading: Int?
    /// Ten links called "Edit" are told apart by where they lead.
    let links = items.reduce(into: [String: Int]()) { count, item in if case .control(let element, _) = item, element.role == "AXLink" { count[element.label, default: 0] += 1 } }
    for (index, item) in items.enumerated() {
        if rowStarts.contains(index) {
            if let rowBegan { longestRow = max(longestRow, lines.count - rowBegan) }
            if lines.last != ROW_LINE { lines.append(ROW_LINE) }
            (rowBegan, heading) = (lines.count, nil)
        }
        switch item {
        case .text(let text, let place):
            if text != last {
                let isShort = text.count <= 80 && !text.contains(where: \.isNewline)
                let shows = place.map { $0.width >= 4 && $0.height >= 4 && frame?.intersects($0) != false } ?? false
                lines.append(isShort && shows ? tag(place.flatMap { textId?(text, $0) }) + text : text)
            }
            // The words beside a switch say what the switch itself says.
            heading = text != last ? lines.count - 1 : nil
            last = text
        case .control(let element, _) where containerRoles.contains(element.role):
            continue
        case .control(let element, _) where element.role == "AXHeading":
            if element.label != last {
                lines.append("# " + element.label)
                heading = lines.count - 1
            }
            last = element.label
        case .control(let element, _) where element.role == "AXCell" && element.label == last:
            continue
        case .control(let element, let value):
            if let line = heading, element.label == last { lines.remove(at: line) }
            heading = nil
            var line = "- \(tag(id(element)))\(roleWords(element.role)) \u{201C}\(element.label)\u{201D}"
            if let value { line += value.isEmpty ? " (empty)" : ": \u{201C}\(value)\u{201D}" }
            // An address cut short on the page: where it leads is what somebody wants of it.
            if element.role == "AXLink", element.label.hasSuffix("\u{2026}"), let target = linkTarget(element) { line += " \u{2192} \(target)" }
            else if element.role == "AXLink", links[element.label] ?? 0 > 2, let target = linkTarget(element).flatMap(shortTarget) { line += " \u{2192} \(target)" }
            if let on = element.on { line += on ? " (on)" : " (off)" }
            if !element.enabled { line += " (unavailable)" }
            // Large enough to draw in: for that its shape matters.
            if let frame, let shown = visibleFrame(of: element, window: frame), shown.width >= 200, shown.height >= 150 {
                line += " (\(Int(shown.width)) \u{D7} \(Int(shown.height)) points)"
            }
            lines.append(line)
            last = element.label
        }
    }
    if let rowBegan { longestRow = max(longestRow, lines.count - rowBegan) }
    return longestRow > 1 ? lines : lines.filter { $0 != ROW_LINE }
}

/// The lines that belong with `hit`: its whole row, or those around it.
public func rowAround(_ hit: Int, in lines: [String], before: Int, after: Int, longest: Int = 14) -> ClosedRange<Int> {
    let start = lines[...hit].lastIndex(of: ROW_LINE), end = lines[hit...].firstIndex(of: ROW_LINE) ?? lines.count
    if let start, start < hit, end - start <= longest { return start...max(hit, end - 1) }
    return max(lines.startIndex, hit - before)...min(lines.endIndex - 1, hit + after)
}

/// What is looked for: the words of each phrase, with "|" between phrases.
func phrases(_ find: String) -> [[Substring]] {
    find.split(separator: "|").map { $0.split(whereSeparator: \.isWhitespace) }.filter { !$0.isEmpty }
}

/// Whether a line has every word of one of the phrases of `find`.
public func says(_ line: String, _ find: String) -> Bool {
    let line = plainBlanks(line)
    return phrases(plainBlanks(find)).contains { $0.allSatisfy { line.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil } }
}

/// The lines with every word of a phrase of `phrase`, each with the two before and after.
func lines(_ lines: [String], about phrase: String) -> [String] {
    let wanted = phrases(plainBlanks(phrase)).flatMap { $0 }
    let hits = lines.indices.filter { says(lines[$0], phrase) }
    var out: [String] = []
    var next = 0
    for hit in hits {
        let row = rowAround(hit, in: lines, before: 2, after: 2)
        let from = max(next, row.lowerBound), to = row.upperBound + 1
        guard from < to else { continue }
        if !out.isEmpty, from > next { out.append("\u{2026}") }
        out += lines[from..<to].map { inBrief($0, about: wanted) }
        next = to
    }
    return out
}

/// A line of a search result: a mail with its whole text is cut to its beginning and the place that was looked for.
func inBrief(_ line: String, about words: [Substring], keeps: Int = 240) -> String {
    guard line.count > keeps else { return line }
    let head = 100, text = plainBlanks(line)
    let start = line.prefix(head) + "\u{2026}"
    let hits = words.compactMap { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]).map { text.distance(from: text.startIndex, to: $0.lowerBound) } }
    guard let last = hits.max(), last >= head else { return String(line.prefix(keeps)) + "\u{2026}" }
    let from = max(head, last - 40)
    return start + (from > head ? "\u{2026}" : "") + line.dropFirst(from).prefix(keeps - head) + (from + keeps - head < line.count ? "\u{2026}" : "")
}

/// A window as an agent reads it; with `find`, only the parts about that and
/// the commands of closed menus that say it. `notes` come first.
public func agentListing(
    app: String, window: String?, reading: WindowReading, find: String? = nil, isLoading: Bool = false,
    notes: [String] = [], menuCommands: [Element] = [], frame: CGRect? = nil, id: (Element) -> String? = { _ in nil },
    textId: ((String, CGRect) -> String)? = nil, isWhole: Bool = false
) -> String {
    let maxListing = isWhole ? maxWholeListing : maxListing
    var out = notes + ["App: \(app)"]
    if let window { out.append("Window: \(window)") }
    if isLoading { out.append("The page is still loading: this may be the old page or a part of the new one.") }
    let all = listingLines(reading.items, frame: frame, id: id, textId: textId, rowStarts: reading.rowStarts)
    let partial = "The window has more than Pirx read. Scroll or open a part of it to see the rest."
    if let find = find?.trimmingCharacters(in: .whitespacesAndNewlines), !find.isEmpty {
        // The words of an address or of a tab are no answer of the page: they come last, and are called so.
        let page = reading.aroundPage.isEmpty ? nil : reading.pageOnly(withAddress: false), place = page == nil ? "window" : "page"
        let found = lines(page.map { listingLines($0.items, frame: frame, id: id, textId: textId, rowStarts: $0.rowStarts) } ?? all, about: find)
        out.append(found.isEmpty
            ? "Nothing in this \(place) says \u{201C}\(find.prefix(100))\u{201D}."
            : "Around \u{201C}\(find.prefix(100))\u{201D}:")
        let missing = phrases(find).map { $0.joined(separator: " ") }.filter { phrase in !found.contains { says($0, phrase) } }
        if !found.isEmpty, !missing.isEmpty { out.append("Not in the text of this \(place): " + missing.map { "\u{201C}\($0)\u{201D}" }.joined(separator: ", ") + ".") }
        append(found, hint: "Look for something more exact to see them.", most: isWhole ? maxListing : maxFound)
        let around = page == nil ? [] : all.filter { line in missing.contains { says(line, $0) } }
        if !around.isEmpty {
            out.append("In the browser around the page:")
            append(around.prefix(8).map { inBrief($0, about: phrases(find).flatMap { $0 }) }, hint: "")
        }
        // A menu with half of its commands named so ("Okno") is no answer; what the window says comes first.
        let matches = menuCommands.filter { !lines([$0.shownName], about: find).isEmpty }, exact = matches.filter { !lines([$0.label], about: find).isEmpty }
        let commands = Array((exact.isEmpty ? matches : exact).prefix(found.isEmpty ? 20 : 8))
        if !commands.isEmpty {
            out.append("In the menus:")
            append(
                commands.map { "- \(tag(id($0)))menu command \u{201C}\($0.shownName)\u{201D}" },
                hint: "Look for something more exact to see them."
            )
        }
        if reading.isPartial { out.append(partial) }
        return out.joined(separator: "\n")
    }
    if !reading.aroundPage.isEmpty {
        let page = reading.pageOnly()
        out.append("Content (the page; controls start with a dash; the buttons, tabs and menus of the browser are left out, `find` has them):")
        let lines = listingLines(page.items.filter { if case .control(let element, _) = $0 { element.role != "AXMenuBarItem" } else { true } }, frame: frame, id: id, textId: textId, rowStarts: page.rowStarts)
        append(isWhole ? lines : shorter(lines), hint: "Call look with `find` to search all of them.")
        if reading.isPartial { out.append(partial) }
        return out.joined(separator: "\n")
    }
    let menus = reading.items.compactMap { item -> String? in
        if case .control(let element, _) = item, element.role == "AXMenuBarItem" { tag(id(element)) + element.label } else { nil }
    }
    if !menus.isEmpty { out.append("Menus: " + menus.joined(separator: ", ")) }
    out.append(all.isEmpty ? "The window shows no controls and no text." : "Content (controls start with a dash\(all.contains(ROW_LINE) ? "; \(ROW_LINE) begins a row" : "")):")
    append(isWhole ? all : shorter(all), hint: "Call look with `find` to search all of them.")
    if reading.isPartial { out.append(partial) }
    return out.joined(separator: "\n")

    func append(_ lines: [String], hint: String, most: Int? = nil) {
        let maxListing = most ?? maxListing
        var length = 0
        for (index, line) in lines.enumerated() {
            guard length + line.count <= maxListing else {
                // One endless line, such as a document, is cut and not left out.
                if index == 0 { out.append(String(line.prefix(maxListing))) }
                let left = lines.count - max(index, 1)
                out.append(left > 0 ? "[\(left) more lines. \(hint)]" : "[The rest is left out.]")
                return
            }
            out.append(line)
            length += line.count + 1
        }
    }
}

/// `lines` with long runs of the same kind of control, such as the filters of a shop, cut to their first ones: what they
/// are is clear from those, and what the page is about comes after them. Nothing between rows of a list is left out.
func shorter(_ lines: [String], keeps: Int = 8, from least: Int = 16) -> [String] {
    func kind(_ line: String) -> String? {
        guard line.hasPrefix("- ["), let end = line.firstIndex(of: "]"), let name = line.firstIndex(of: "\u{201C}"), end < name else { return nil }
        let role = line[line.index(after: end)..<name].trimmingCharacters(in: .whitespaces)
        return ["check box", "link", "button", "radio button"].contains(role) ? role : nil
    }
    var out: [String] = [], index = 0
    while index < lines.count {
        guard let role = kind(lines[index]) else {
            out.append(lines[index])
            index += 1
            continue
        }
        // A short text between two of them, such as the number of hits, belongs to the run.
        var end = index, hits = [index]
        while end + 1 < lines.count {
            if kind(lines[end + 1]) == role { end += 1; hits.append(end) } else if end + 2 < lines.count, lines[end + 1].count < 30, !lines[end + 1].hasPrefix("- "), !lines[end + 1].hasPrefix("#"),
                lines[end + 1] != ROW_LINE, kind(lines[end + 2]) == role { end += 2; hits.append(end) } else { break }
        }
        if hits.count >= least {
            out += lines[index...hits[keeps - 1]]
            out.append("[\(hits.count - keeps) more of these: \(role). Look with `find` for one of them.]")
        } else { out += lines[index...end] }
        index = end + 1
    }
    return out
}

/// Blanks of all kinds as plain ones: pages and macOS put unbreakable ones between "Wybrano" and "14".
public func plainBlanks(_ text: String) -> String {
    String(text.map { "\u{A0}\u{202F}\u{2007}\u{2009}".contains($0) ? " " : $0 == "\u{2011}" ? "-" : $0 })
}

/// "AXPopUpButton" as "pop up button".
public func roleWords(_ role: String) -> String {
    var words = ""
    for character in role.hasPrefix("AX") ? role.dropFirst(2) : role[...] {
        if character.isUppercase, !words.isEmpty { words.append(" ") }
        words.append(character.lowercased())
    }
    return words
}
