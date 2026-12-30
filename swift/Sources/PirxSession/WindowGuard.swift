import AppKit
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// WindowGuard — work in the background stays in its own window and tab
//
// An app has one window that gets the keys, and a browser shows one tab of it.
// When the person goes to another one, that is it from then on, and the next
// step would land in whatever they have there. So both are remembered. In
// another window they disturb nothing: the work goes on in its own, and only
// keys wait. On another tab the page of the work does not show at all; it is
// opened again, then in a window of its own.
// ---------------------------------------------------------------------------

struct WorkWindow: Sendable {
    var pid: Int32
    var ref: AXRef
    /// The tab that showed, in a browser.
    var tab: AXRef?
    /// The window it hangs on, when it is only a sheet over one: a question, or a file to choose.
    var under: AXRef?
    /// The tab that showed in it then.
    var tabUnder: AXRef?
}

/// How things were when the last step began.
struct StepStart: Sendable {
    var ms: Double, pid: Int32
    var window: AXRef?
}

/// What the person has in the app of the work now.
enum Theirs: Equatable {
    case window(String), tab(String), fullScreen(String)

    /// For a key or a command of the menu bar.
    var refusal: String {
        switch self {
        case .window(let title):
            "keys would go to \u{201C}\(title.prefix(80))\u{201D}, the window the person is in now. Clicks and `set` still work in yours: use those, or try the keys again later"
        case .fullScreen(let title):
            "the person has \u{201C}\(title.prefix(80))\u{201D} on the whole screen of this browser, and keys would take it away from them. Reading, clicks by `id` and plain fields still work in your window; for the rest wait until they are back, or tell them what is left"
        case .tab(let title):
            "the person has gone to another tab, \u{201C}\(title.prefix(80))\u{201D}, and your page does not show. `open` its address again: it gets a window of its own. Only when they asked you to work in what they have now, `open` the app by its name first"
        }
    }
}

extension RealSession {
    private func stay(in window: AXRef, pid: Int32) {
        let tab = PirxCore.isBrowserApp(NSRunningApplication(processIdentifier: pid)?.localizedName) ? AXActions.shownTab(in: window) : nil
        let under = TargetReader.text(window.element, "AXRole") == "AXSheet" ? AXActions.window(under: window) : nil
        let tabUnder = under.flatMap { under in workWindow.flatMap { $0.ref.isSame(as: under) ? $0.tab : nil } }
        workWindow = WorkWindow(pid: pid, ref: window, tab: tab, under: under, tabUnder: tabUnder)
        if let tab { withLock { if !workTabs.contains(where: { $0.isSame(as: tab) }) { workTabs.append(tab) } } }
    }

    /// Follow the work to where its own step has led, and nowhere else. Returns what the person has there instead.
    @discardableResult
    func followWindow(pid: Int32) -> Theirs? {
        guard liveScreenIsReal, targetOverride == nil, let turn = runningClaudeTurn, guest != nil || turn.staysBehind || turn.behind != nil || workWindow != nil,
            let now = focusedWindow(of: pid) else { return nil }
        // Its window is closed: what shows now is the person's until something is opened.
        if withLock({ closedIn }) == pid { return .tab(windowTitle(now)) }
        guard let work = workWindow, work.pid == pid else {
            stay(in: now, pid: pid)
            return nil
        }
        let start = withLock { stepStart }
        let isOurs = Self.isOurs(stepMs: start?.pid == pid ? start?.ms : nil, pressedMs: lastPress(in: pid)) && !SharedApp.isWithAnother(pid)
        guard AXActions.exists(work.ref) else {
            // Answered: the work goes on in the window it lay over.
            if let under = work.under, AXActions.exists(under) {
                if let tab = work.tabUnder { workWindow = WorkWindow(pid: pid, ref: under, tab: tab) } else { stay(in: under, pid: pid) }
                return followWindow(pid: pid)
            }
            workWindow = nil
            withLock { closedIn = pid }
            return .tab(windowTitle(now))
        }
        if !work.ref.isSame(as: now) {
            if isOurs, let before = start?.window, !before.isSame(as: now) {
                stay(in: now, pid: pid)
                return nil
            }
            if let tab = work.tab, !AXActions.isShown(tab) { return .tab(windowTitle(work.ref)) }
            return isInFront(pid) && isFullScreen(now) ? .fullScreen(windowTitle(now)) : .window(windowTitle(now))
        }
        if let tab = work.tab, !AXActions.isShown(tab) {
            // After its own tab is closed the browser shows the one next to it: often the person's.
            let shows = AXActions.shownTab(in: now), isKnown = shows.map { shows in withLock { workTabs.contains { $0.isSame(as: shows) } } } ?? false
            // In the window Pirx has opened, a tab of the work is one whoever turned to it.
            let isOwn = withLock { openedWindow }.map(work.ref.isSame) == true
            // Nobody but Pirx has touched that window since: a browser can name the tab from before for a moment after a new one is open.
            let isUntouched = isOwn && LiveClock.nowMs() < withLock { ownUntilMs } && withLock { ownSinceMs }.map { lastPress(in: pid) < $0 } == true && !SharedApp.isWithAnother(pid)
            guard isUntouched || isKnown && isOwn || isOurs && (AXActions.exists(tab) || isKnown) else { return .tab(windowTitle(now)) }
            stay(in: now, pid: pid)
        }
        return nil
    }

    /// Whether what changed in the app came from the last step: the person has pressed nothing in that app since it began.
    static func isOurs(stepMs: Double?, pressedMs: Double) -> Bool { stepMs.map { pressedMs < $0 } ?? false }

    /// The person is in this browser right now: a new tab would take the place of what they look at.
    /// Its window comes up for a moment, and theirs is put back by `giveWindowBack`.
    func openOwnWindow(pid: Int32) async -> Bool {
        await waitForPause(in: pid)
        withLock { ownSinceMs = LiveClock.nowMs() }
        // Next to a film on the whole screen the new window gets a screen of its own and is hidden as soon as the film is
        // back. Chrome describes a hidden page only when it has described others before.
        if watchesFullScreen(in: pid) { for _ in 0..<25 where pageHost(pid: pid) == nil { try? await Task.sleep(for: .milliseconds(100)) } }
        guard let theirs = focusedWindow(of: pid), let combo = KeyCombo(machine: "cmd+n"), let command = PirxCore.menuCommand(for: combo, pid: pid), AXActions.choose(command) else { return false }
        for _ in 0..<30 {
            if let new = focusedWindow(of: pid), !new.isSame(as: theirs) {
                workWindow = WorkWindow(pid: pid, ref: new, tab: nil)
                putWindowBack()
                withLock { (windowToGiveBack, openedWindow, justOpened, tabBefore) = (theirs, new, new, nil) }
                return true
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }

    /// The person has a window of this browser on the whole screen: another one in front would take the film away from them.
    func watchesFullScreen(in pid: Int32) -> Bool { isInFront(pid) && focusedWindow(of: pid).map(isFullScreen) == true }
    private func isFullScreen(_ window: AXRef) -> Bool {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(window.element, "AXFullScreen" as CFString, &value) == .success && value as? Bool == true
    }

    /// A new window of Safari has an empty tab of its own, and the page goes into a second one. All that is in there at first is Pirx's.
    func ownWholeNewWindow() {
        guard let own = withLock({ tabBefore == nil ? justOpened : nil }), withLock({ openedWindow })?.isSame(as: own) == true else { return }
        let tabs = AXActions.tabs(in: own)
        withLock { workTabs += tabs.filter { tab in !workTabs.contains { $0.isSame(as: tab) } } }
    }

    /// The next address goes into the window that was opened for the work before: all of a session is in one place.
    func useOwnWindow(pid: Int32) async -> Bool {
        guard let own = withLock({ openedWindow }), AXActions.exists(own), workWindow?.pid ?? pid == pid else { return false }
        await waitForPause(in: pid)
        withLock { ownSinceMs = LiveClock.nowMs() }
        let theirs = focusedWindow(of: pid)
        guard await makeMain(own, pid: pid) else { return false }
        workWindow = WorkWindow(pid: pid, ref: own, tab: nil)
        withLock { (windowToGiveBack, justOpened, tabBefore) = (theirs.flatMap { $0.isSame(as: own) ? nil : $0 }, own, AXActions.shownTab(in: own)) }
        return true
    }

    /// The next page in the window of the work, without macOS: given an address by it, Chrome comes to the front for a moment
    /// and takes the letters the person is typing elsewhere. So a new tab is taken from the menu, and the address goes into its field.
    func openQuietly(_ url: URL, pid: Int32) async -> Bool {
        guard liveScreenIsReal, !isInFront(pid), let id = bundleIdentifier(pid: pid)?.lowercased(), WebAccessibility.chromiumBrowsers.contains(where: id.hasPrefix), !id.hasPrefix("org.mozilla"),
            let own = withLock({ openedWindow }), let poster = liveInput().poster as? CGEventPoster, let combo = KeyCombo(machine: "cmd+t"), let command = PirxCore.menuCommand(for: combo, pid: pid) else { return false }
        let before = AXActions.shownTab(in: own)
        guard AXActions.choose(command) else { return false }
        var field: AXUIElement?
        for _ in 0..<20 where field == nil {
            try? await Task.sleep(for: .milliseconds(30))
            guard let shown = AXActions.shownTab(in: own), before.map(shown.isSame) != true, focusedWindow(of: pid)?.isSame(as: own) == true else { continue }
            field = AXActions.addressField(in: own)
        }
        guard let field else { return false }
        AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        // The browser completes an address from its history, and Return would open that one: "?x=10" became "?x=1000".
        // It does not after a space, and it cuts the space off.
        let address = url.absoluteString
        guard AXUIElementSetAttributeValue(field, kAXValueAttribute as CFString, (address + " ") as CFString) == .success else { return false }
        try? await Task.sleep(for: .milliseconds(60))
        guard TargetReader.text(field, "AXValue").trimmingCharacters(in: .whitespaces) == address else { return false }
        // They may have come to this browser meanwhile: then Return would send what they write.
        guard !isInFront(pid), focusedWindow(of: pid)?.isSame(as: own) == true else { return false }
        poster.aim(at: pid)
        let enter = KeyCombo(modifiers: [], key: "return")
        poster.keyDown(enter)
        poster.keyUp(enter)
        poster.aim(at: nil)
        for _ in 0..<100 {
            try? await Task.sleep(for: .milliseconds(30))
            if let now = pageURL(in: own), now.host() == url.host() || now.scheme != "chrome" && now.absoluteString != "about:blank" && url.host() != nil && now.host() != nil { break }
        }
        ownWholeNewWindow()
        withLock { windowToGiveBack = nil }
        // The address is given: another way now would open it twice.
        return true
    }

    /// The person has gone into the very window of the work: then it is theirs until they say so.
    var isPersonInWork: Bool {
        guard let work = workWindow, isInFront(work.pid) else { return false }
        return focusedWindow(of: work.pid)?.isSame(as: work.ref) == true
    }

    /// They type in this browser: a new window takes their next letters. So it waits for a pause, but not forever.
    private func waitForPause(in pid: Int32) async {
        let began = LiveClock.nowMs()
        while isInFront(pid), LiveClock.nowMs() - lastPersonInput < 1500, LiveClock.nowMs() - began < 15_000 { try? await Task.sleep(for: .milliseconds(100)) }
    }

    /// The window of the app that gets its keys from now on.
    private func makeMain(_ window: AXRef, pid: Int32) async -> Bool {
        for round in 0..<12 {
            if focusedWindow(of: pid)?.isSame(as: window) == true {
                if round > 0 { keyboardBehindIsStale(pid: pid, now: true) }
                return true
            }
            AXUIElementSetAttributeValue(window.element, kAXMainAttribute as CFString, kCFBooleanTrue)
            try? await Task.sleep(for: .milliseconds(40))
        }
        return false
    }

    /// Keys and a real click need the window of the work to be the one with the focus. While the person is in another app
    /// that costs them nothing. In the same app it comes up for a moment, and only once they have let go of the Mac.
    /// False: it is not to be had now.
    func borrowFocus(pid: Int32) async -> Bool {
        guard let work = workWindow, work.pid == pid, AXActions.exists(work.ref), let theirs = focusedWindow(of: pid) else { return false }
        let isFront = isInFront(pid)
        // Still borrowed from the step before: the person may have come back to it since.
        if theirs.isSame(as: work.ref) { return !(isFront && withLock { borrowedFrom } != nil && LiveClock.nowMs() - lastPersonInput < 1500) }
        if isFront, LiveClock.nowMs() - lastPersonInput < 4000 || isFullScreen(theirs) { return false }
        guard await makeMain(work.ref, pid: pid) else { return false }
        if isFront { AXUIElementPerformAction(work.ref.element, kAXRaiseAction as CFString) }
        withLock { if borrowedFrom == nil { borrowedFrom = (pid, theirs) } }
        return true
    }

    /// After the step: what the person had there has the focus again. Not when the step itself has led to another window.
    func returnFocus() async {
        guard let (pid, theirs) = withLock({ defer { borrowedFrom = nil }; return borrowedFrom }) else { return }
        // The app takes in the last key first.
        try? await Task.sleep(for: .milliseconds(150))
        guard let work = workWindow, focusedWindow(of: pid)?.isSame(as: work.ref) == true, AXActions.exists(theirs) else { return }
        if isInFront(pid) { AXUIElementPerformAction(theirs.element, kAXRaiseAction as CFString) }
        AXUIElementSetAttributeValue(theirs.element, kAXMainAttribute as CFString, kCFBooleanTrue)
    }

    /// The session is done: its window goes, with every tab it opened there. What the person has added to it stays.
    func closeOwnWindow() async {
        guard let own = withLock({ defer { openedWindow = nil }; return openedWindow }), AXActions.exists(own) else { return }
        let ours = withLock { workTabs }
        var tabs = AXActions.tabs(in: own), app: pid_t = 0
        // A browser that is busy names no tab at first. Only Safari shows none when it has a single page.
        for _ in 0..<5 where tabs.isEmpty {
            try? await Task.sleep(for: .milliseconds(150))
            tabs = AXActions.tabs(in: own)
        }
        AXUIElementGetPid(own.element, &app)
        guard !tabs.isEmpty || bundleIdentifier(pid: app) == "com.apple.Safari" && pageHost(in: own).map({ host in withLock { openedHosts.contains(host) } }) == true else { return }
        if tabs.allSatisfy({ tab in ours.contains { $0.isSame(as: tab) } }) { AXActions.closeWindow(own) } else {
            for tab in tabs where ours.contains(where: { $0.isSame(as: tab) }) { AXActions.close(tab) }
        }
        for _ in 0..<20 where AXActions.exists(own) { try? await Task.sleep(for: .milliseconds(50)) }
    }

    /// Chrome comes forward with a new window, whoever is in front. Until this is cancelled, the person's app is put back at once.
    func keepBehind(_ pid: Int32) -> Task<Void, Never>? {
        guard let front = NSWorkspace.shared.frontmostApplication?.processIdentifier, front != pid else { return nil }
        return Task {
            let began = LiveClock.nowMs()
            var front = front, times = 0
            // After the second time it is the person who wants to be there: a swipe is seen by nothing here.
            while !Task.isCancelled, times < 2, LiveClock.nowMs() - began < 8000 {
                if let now = NSWorkspace.shared.frontmostApplication?.processIdentifier, now != pid { front = now } else if lastSwitchByPersonMs > began - 1500 { return } else {
                    // Asked for by an app that is not in front itself, `activate` is often ignored.
                    AXUIElementSetAttributeValue(AXUIElementCreateApplication(front), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
                    times += 1
                    for _ in 0..<10 where isInFront(pid) { try? await Task.sleep(for: .milliseconds(30)) }
                }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    /// Once the address has reached the new window, and before anything else: what the person types meanwhile would land there.
    func giveWindowBack(pid: Int32) async {
        guard let theirs = withLock({ defer { windowToGiveBack = nil }; return windowToGiveBack }), let new = withLock({ justOpened }) else { return }
        let before = withLock { tabBefore }, title = withLock { titleBefore }
        // A Chrome that has just been asked for its pages does not name them yet, but the window is called something else already.
        for _ in 0..<12 where (before != nil || title == nil || windowTitle(new) == title) && pageHost(in: new) == nil || before.map({ before in AXActions.shownTab(in: new)?.isSame(as: before) ?? true }) == true { try? await Task.sleep(for: .milliseconds(80)) }
        // In another app they would come up over what the person works in.
        if isInFront(pid) { AXUIElementPerformAction(theirs.element, kAXRaiseAction as CFString) }
        AXUIElementSetAttributeValue(theirs.element, kAXMainAttribute as CFString, kCFBooleanTrue)
        try? await Task.sleep(for: .milliseconds(150))
        if isFullScreen(theirs) {
            // macOS is still sliding to the new screen and does not listen: again, until the film has been back for a while.
            var isBack = 0
            for _ in 0..<30 where isBack < 6 && isInFront(pid) {
                if focusedWindow(of: pid)?.isSame(as: theirs) == true { isBack += 1 } else {
                    isBack = 0
                    AXUIElementPerformAction(theirs.element, kAXRaiseAction as CFString)
                    AXUIElementSetAttributeValue(theirs.element, kAXMainAttribute as CFString, kCFBooleanTrue)
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
            return
        }
        await stayAwake()
    }

    /// A browser puts a page to sleep when other windows cover all of it: nothing loads and nothing scrolls. So the window
    /// Pirx has opened shows a strip, under the Dock or at a side. A window of the person is never moved.
    func stayAwake() async {
        guard liveScreenIsReal, let own = withLock({ openedWindow }), let number = windowNumber(own), Behind.isCovered(number),
            let frame = AXActions.frame(of: own), let screen = NSScreen.screens.first, let place = NSScreen.screens.first(where: { Self.flipped($0.frame, on: screen).intersects(frame) })
        else { return }
        let all = Self.flipped(place.frame, on: screen), free = Self.flipped(place.visibleFrame, on: screen), strip = 40.0
        withLock { if movedFrom == nil { movedFrom = frame.origin } }
        let places = [
            CGPoint(x: frame.minX, y: min(free.maxY, all.maxY - strip) + strip - frame.height),
            CGPoint(x: all.maxX - strip, y: frame.minY), CGPoint(x: all.minX + strip - frame.width, y: frame.minY),
        ]
        for point in places {
            AXActions.move(own, to: point)
            try? await Task.sleep(for: .milliseconds(120))
            if !Behind.isCovered(number, now: AXActions.frame(of: own)) { return }
        }
        AXActions.move(own, to: frame.origin)
    }

    /// The work is over: what is left of its window comes back from the edge of the screen.
    func putWindowBack() {
        guard let (own, place) = withLock({ defer { movedFrom = nil }; return movedFrom.flatMap { place in openedWindow.map { ($0, place) } } }), AXActions.exists(own) else { return }
        AXActions.move(own, to: place)
    }

    /// From the corner macOS counts screens from to the one it counts windows from.
    static func flipped(_ frame: CGRect, on first: NSScreen) -> CGRect { CGRect(x: frame.minX, y: first.frame.maxY - frame.maxY, width: frame.width, height: frame.height) }

    /// After an address was opened: its tab is the one of the work. True when the person has another window in front of it.
    func workIn(page address: String, pid: Int32) async -> Bool {
        guard liveScreenIsReal, targetOverride == nil, let turn = runningClaudeTurn, guest != nil || turn.staysBehind || turn.behind != nil, let host = URL(string: address)?.host().map(Vault.plainHost) else { return false }
        let own = withLock { defer { (justOpened, closedIn) = (nil, nil) }; return justOpened }, before = withLock { own == nil ? nil : tabBefore }
        if own != nil { withLock { ownUntilMs = LiveClock.nowMs() + 3000 } }
        // The browser puts it into the window that was last used, which is the one with the focus.
        guard let mine = own ?? focusedWindow(of: pid) else { return false }
        // A site can send one on to another, so this is no more than a wait.
        // On the same site the address says nothing: then the tab from before has to be gone.
        for _ in 0..<20 where pageHost(in: mine) != host || before.flatMap({ before in AXActions.shownTab(in: mine)?.isSame(as: before) }) == true { try? await Task.sleep(for: .milliseconds(100)) }
        stay(in: mine, pid: pid)
        return own != nil
    }
}
