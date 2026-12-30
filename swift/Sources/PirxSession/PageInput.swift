import AppKit
import ApplicationServices
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// PageInput: a page gets what it gets from a person
//
// Pressing through Accessibility and putting text into a field at once leaves
// out most of what a page listens to: the pointer coming near, the button going
// down and up, each key. Menus that open on hover, hints under a search field
// and checks while typing stay silent then. So in pages the pointer travels to
// the control and the text comes key by key. The events go to the browser
// alone: the person's own pointer stays. Tests for a person are the person's to
// answer (PageChallenge).
// ---------------------------------------------------------------------------

enum PageInput {
    /// Up to here text is typed key by key; longer ones go in as if pasted.
    static let typedLength = 300

    struct Step: Equatable { var point: CGPoint, afterMs: Double }

    /// The way of a hand: slow at both ends, not quite straight.
    static func way(from: CGPoint, to: CGPoint, bend: Double = .random(in: -0.12...0.12)) -> [Step] {
        let distance = hypot(to.x - from.x, to.y - from.y)
        guard distance > 3 else { return [Step(point: to, afterMs: 0)] }
        let count = min(14, max(4, Int(distance / 45))), total = min(260, 90 + distance * 0.25)
        let side = CGPoint(x: -(to.y - from.y) * bend, y: (to.x - from.x) * bend)
        return (1...count).map { index in
            let t = Double(index) / Double(count), eased = t * t * t * (10 - 15 * t + 6 * t * t), arc = 4 * eased * (1 - eased)
            return Step(point: CGPoint(x: (from.x + (to.x - from.x) * eased + side.x * arc).rounded(), y: (from.y + (to.y - from.y) * eased + side.y * arc).rounded()), afterMs: total / Double(count))
        }
    }

    /// A place on the control near its middle, never outside of it.
    static func place(on frame: CGRect) -> CGPoint {
        let x = min(8, frame.width * 0.2), y = min(5, frame.height * 0.2)
        return CGPoint(x: (frame.midX + .random(in: -x...x)).rounded(), y: (frame.midY + .random(in: -y...y)).rounded())
    }

    /// How long the key stays down, and the pause after it, for each letter. A long text is typed faster, so that nobody waits for it.
    static func rhythm(_ text: String) -> [(holdMs: Double, pauseMs: Double)] {
        let each = min(75, max(9, 2600 / Double(max(1, text.count))))
        return text.map { letter in
            let pause = each * 0.6 * .random(in: 0.6...1.5) * (letter == " " || letter.isPunctuation ? 1.4 : 1)
            return (each * 0.4 * .random(in: 0.8...1.2), pause)
        }
    }

    /// Whether the first letter of `option` chooses it at once, in a closed list that says `current`: the next one that begins so.
    static func leadsStraight(to option: String, from current: String, in options: [String]) -> Bool {
        guard let letter = option.first?.lowercased(), let at = options.firstIndex(of: current), options.filter({ $0 == option }).count == 1 else { return false }
        return (options[(at + 1)...] + options[...at]).first { $0.lowercased().hasPrefix(letter) } == option
    }

    /// Never sleeps longer than asked by much, and hears a stop between two events.
    static func rest(_ ms: Double) { if ms > 0 { usleep(UInt32(ms * 1000)) } }
}

/// Opening one page of a site after another, without a model that thinks in between, is a burst no person makes and a
/// load for the site. The first pages go at once.
final class SitePace: @unchecked Sendable {
    static let shared = SitePace()
    static let most = 12, withinMs = 30_000.0
    private let lock = NSLock()
    private var opened: [String: [Double]] = [:]

    /// How long to wait before the next page of `host`; it counts as opened after that.
    func delayMs(for host: String, now: Double = LiveClock.nowMs()) -> Double {
        lock.withLock {
            let recent = (opened[host] ?? []).filter { now - $0 < Self.withinMs }
            let wait = recent.count < Self.most ? 0 : max(0, recent[recent.count - Self.most] + Self.withinMs - now)
            opened[host] = recent + [now + wait]
            return wait
        }
    }

    func wait(for address: String?) async {
        guard let host = address.flatMap({ URL(string: $0)?.host() })?.lowercased(), !["localhost", "127.0.0.1", "::1"].contains(host) else { return }
        let ms = delayMs(for: host)
        if ms > 0 { try? await Task.sleep(for: .milliseconds(ms)) }
    }
}

extension CGEventPoster {
    /// A click in a page of `pid`, with the way there. The person's pointer does not move. False: stopped before the click.
    /// `isThere` is asked last: the page can have moved under the pointer, or opened a menu there.
    func clickInPage(at point: CGPoint, from start: CGPoint?, pid: pid_t, isThere: () -> Bool, while goesOn: () -> Bool) -> Bool {
        guard let window = Behind.window(of: pid, at: point) else { return false }
        func send(_ type: CGEventType, _ at: CGPoint) {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: at, mouseButton: .left)
            if type != .mouseMoved { event?.setIntegerValueField(.mouseEventClickState, value: 1) }
            sendInPage(event, to: window, at: at, pid: pid)
        }
        let from = start.flatMap { window.frame.contains($0) ? $0 : nil }
            ?? CGPoint(x: point.x + .random(in: 60...180) * (point.x > window.frame.midX ? -1 : 1), y: point.y + .random(in: 40...140) * (point.y > window.frame.midY ? -1 : 1))
        // Chrome passes no movement on to a page that another window hides there.
        for step in Behind.owner(at: point) == pid ? PageInput.way(from: from, to: point) : [] {
            guard goesOn() else { return false }
            send(.mouseMoved, step.point)
            PageInput.rest(step.afterMs)
        }
        PageInput.rest(.random(in: 35...80))
        guard isThere(), goesOn() else { return false }
        send(.leftMouseDown, point)
        PageInput.rest(.random(in: 45...85))
        send(.leftMouseUp, point)
        return true
    }

    /// `text` key by key, to `pid` alone. Returns false when it was stopped on the way.
    func typeInPage(_ text: String, pid: pid_t, while goesOn: () -> Bool) -> Bool {
        for (letter, beat) in zip(text, PageInput.rhythm(text)) {
            guard goesOn() else { return false }
            let units = Array(String(letter).utf16)
            // "ą" has no key of its own: it is the one of "a".
            let plain = String(letter).folding(options: .diacriticInsensitive, locale: nil)
            let code = KeyCodes.keyCode(for: letter == " " ? "space" : plain) ?? 0
            let isUpper = plain != plain.lowercased() || KeyCodes.needsShiftForSymbol(plain)
            for isDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: isDown)
                event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                event?.flags = isUpper ? .maskShift : []
                sendInPage(event, pid: pid)
                PageInput.rest(isDown ? beat.holdMs : beat.pauseMs)
            }
        }
        return true
    }
}

extension AXActions {
    /// Whether a click at `point` reaches `element`: what lies there is the control itself or a part of it. A banner over the page is not.
    static func isOnTop(_ element: Element, at point: CGPoint, pid: pid_t) -> Bool {
        guard let target = element.ref?.element else { return false }
        AXUIElementSetMessagingTimeout(target, 0.3)
        let path = around(target)
        guard let window = path.first(where: { role($0) == "AXWindow" }), let page = path.last(where: { role($0) == "AXWebArea" }) else { return false }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        // Chrome answers from what it knew before, and looks only then: the second answer counts.
        for round in 0..<2 {
            if round > 0 { usleep(25_000) }
            var hit: AXUIElement?
            guard AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &hit) == .success, let hit else { break }
            let over = [hit] + around(hit)
            if over.contains(where: { CFEqual($0, target) }) {
                if round == 1 { return true }
                continue
            }
            // Another window of the same browser lies over this one, and macOS looks no further.
            if !over.contains(where: { CFEqual($0, window) }) { break }
            if round == 1 { return false }
        }
        var left = 3000
        guard let top = topmost(in: page, at: point, left: &left, depth: 0) else { return false }
        return CFEqual(top, target) || around(top, upTo: 12).contains { CFEqual($0, target) }
    }

    /// What of the page lies over a plain text that is to be clicked, by its words: a question about cookies takes the click, and
    /// unlike a button a text cannot be pressed without the mouse. Nil when nothing does, or it is not certain.
    static func cover(on text: Element, pid: pid_t) -> String? {
        let app = AXUIElementCreateApplication(pid), point = CGPoint(x: text.center.x, y: text.center.y), wanted = plainBlanks(text.label)
        AXUIElementSetMessagingTimeout(app, 0.3)
        var over: [AXUIElement] = []
        // As in `isOnTop`: the second answer counts.
        for round in 0..<2 {
            if round > 0 { usleep(25_000) }
            var hit: AXUIElement?
            guard AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &hit) == .success, let hit else { return nil }
            over = [hit] + around(hit)
            guard let window = workingWindow(of: pid) else { return nil }
            // Another window of the browser lies over this one: then by the order of the page.
            if !over.contains(where: { CFEqual($0, window.element) }) {
                var left = 3000
                guard let page = page(in: window.element), let top = topmost(in: page, at: point, left: &left, depth: 0) else { return nil }
                over = [top] + around(top)
                // That order is not what is drawn: a foot of the page can reach under everything. Only a dialog is sure to be on top,
                // or a question about cookies: it says so, and has a button.
                guard over.prefix(while: { role($0) != "AXWebArea" }).contains(where: { ["AXApplicationDialog", "AXApplicationAlertDialog"].contains(TargetReader.text($0, "AXSubrole")) || asksForCookies($0) }) else { return nil }
            }
            guard over.contains(where: { role($0) == "AXWebArea" }) else { return nil }
            if round == 0 { continue }
            for (index, part) in over.prefix(3).enumerated() {
                // What lies around it says it as well, but so does the whole page around a cover.
                if index > 0, (frame(of: AXRef(part))?.height ?? .infinity) > text.height * 3 + 40 { break }
                if words(in: part, depth: 5).map(plainBlanks).contains(where: { $0.contains(wanted) || $0.count > 2 && wanted.contains($0) }) { return nil }
            }
        }
        for part in over.prefix(6) where role(part) != "AXWebArea" {
            let said = words(in: part, depth: 4).joined(separator: " ")
            if !said.isEmpty { return String(said.prefix(120)) }
        }
        return ""
    }

    private static func asksForCookies(_ part: AXUIElement) -> Bool {
        var hasButton = false
        func look(_ element: AXUIElement, _ depth: Int) {
            guard depth > 0, !hasButton else { return }
            var children: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .success else { return }
            for child in (children as? [AXUIElement] ?? []).prefix(12) { if role(child) == "AXButton" { hasButton = true } else { look(child, depth - 1) } }
        }
        guard words(in: part, depth: 6).contains(where: { said in ["cookie", "ciastecz"].contains { said.localizedCaseInsensitiveContains($0) } }) else { return false }
        look(part, 6)
        return hasButton
    }

    private static func page(in window: AXUIElement) -> AXUIElement? {
        var level = [window], seen = 0
        while !level.isEmpty, seen < 400 {
            var next: [AXUIElement] = []
            for element in level {
                seen += 1
                if role(element) == "AXWebArea" { return element }
                var children: CFTypeRef?
                if AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .success { next += children as? [AXUIElement] ?? [] }
            }
            level = next
        }
        return nil
    }

    /// The last thing drawn at `point`, by the order of the page. What lies over the page through its style alone is missed.
    private static func topmost(in node: AXUIElement, at point: CGPoint, left: inout Int, depth: Int) -> AXUIElement? {
        guard depth < 60 else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(node, kAXChildrenAttribute as CFString, &value) == .success, let children = value as? [AXUIElement] else { return node }
        for child in children.reversed() {
            left -= 1
            guard left > 0 else { return nil }
            guard frame(of: AXRef(child))?.contains(point) == true else { continue }
            return topmost(in: child, at: point, left: &left, depth: depth + 1)
        }
        return node
    }

    private static func role(_ element: AXUIElement) -> String? { TargetReader.text(element, "AXRole") }

    /// What `element` lies in, from the inside out.
    static func around(_ element: AXUIElement, upTo most: Int = 80) -> [AXUIElement] {
        var out: [AXUIElement] = [], parent: CFTypeRef?
        while out.count < most, AXUIElementCopyAttributeValue(out.last ?? element, kAXParentAttribute as CFString, &parent) == .success, let next = parent, CFGetTypeID(next) == AXUIElementGetTypeID() {
            out.append(unsafeDowncast(next, to: AXUIElement.self))
        }
        return out
    }
}
