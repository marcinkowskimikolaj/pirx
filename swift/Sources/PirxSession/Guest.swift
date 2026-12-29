import AppKit
import Foundation
import PirxCore

// ---------------------------------------------------------------------------
// Guest — a session of Claude Code or Codex works the Mac through Pirx
//
// The session in the terminal is the brain, so nothing it knows has to be told
// to another model. It gets the tools Pirx's own model has, and a copy of Pirx
// of its own (`--gosc`): that one works behind the terminal, with the same bar,
// questions and Esc as ever, and leaves the person's Pirx free.
// ---------------------------------------------------------------------------

public final class GuestBrain: Brain, @unchecked Sendable {
    /// What the main Pirx gives the copy it starts for a guest.
    public static let tokenKey = "PIRX_GOSC", looksOnlyKey = "PIRX_GOSC_PATRZY", aloneKey = "PIRX_GOSC_SAMO"
    /// In a guest's copy: the session it is for.
    public static let ownToken = ProcessInfo.processInfo.environment[tokenKey]

    public let token: String
    public let socket: URL
    /// The person lets agents read and nothing more.
    let looksOnly: Bool
    /// The person gives the work in the terminal and is not asked again about its steps.
    let worksAlone: Bool
    private let lock = NSLock()
    private var handler: Handler?
    private var hasBegun = false, hasEnded = false
    private var notes: [String] = []
    private var calledAt = Date(), running = 0, told = 0
    /// About how many tokens the session has read in Pirx's answers.
    var toldTokens: Int { lock.withLock { told * 10 / 33 } }

    public init(token: String, socket: URL = AgentSocket.ownURL(), looksOnly: Bool = false, worksAlone: Bool = false) {
        (self.token, self.socket, self.looksOnly, self.worksAlone) = (token, socket, looksOnly, worksAlone)
    }

    public func warm() {}
    public func ask(_ prompt: String, handler: @escaping Handler) {
        lock.withLock { (self.handler, hasBegun, hasEnded) = (handler, true, false) }
    }
    public var isAsking: Bool { lock.withLock { handler != nil } }
    public var hasUnread: Bool { lock.withLock { !notes.isEmpty } }
    /// What the person adds in the bar goes with the next reply.
    public func steer(_ text: String) -> Bool {
        lock.withLock {
            guard handler != nil else { return false }
            notes.append(text)
            return true
        }
    }
    public func interrupt() { lock.withLock { (handler, hasEnded) = (nil, hasBegun) } }
    public func reset() { interrupt() }

    private var yeses: Set<String> = []
    func noteYes(to action: PlannedAction, in bundleId: String?) {
        guard case .click(let element, _, _) = action, let bundleId, !element.label.isEmpty else { return }
        lock.withLock { _ = yeses.insert(bundleId + "|" + element.label) }
    }
    func hasYes(to name: String, in bundleId: String?) -> Bool {
        guard let bundleId, !name.isEmpty else { return false }
        return lock.withLock { yeses.contains(bundleId + "|" + name) }
    }

    /// The session is done with Pirx, or is gone.
    public func finish(_ text: String) {
        let handler = lock.withLock {
            defer { (self.handler, hasEnded) = (nil, true) }
            return self.handler
        }
        handler?(.done(text))
    }

    /// Nothing was asked for so long that this copy goes by itself. The session may then begin anew without asking anyone.
    public func finishQuietly() {
        let mark = Self.quietMark(socket, token), files = FileManager.default, folder = mark.deletingLastPathComponent()
        for old in (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        where old.lastPathComponent.hasPrefix("cisza-") && ((try? old.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast) < Date().addingTimeInterval(-86_400) {
            try? files.removeItem(at: old)
        }
        files.createFile(atPath: mark.path, contents: nil)
        finish("")
    }
    static func quietMark(_ socket: URL, _ token: String) -> URL { socket.deletingLastPathComponent().appendingPathComponent("cisza-\(token)") }

    public var isOver: Bool { lock.withLock { hasEnded } }
    /// How long the session has asked for nothing. A step that waits for the person is no silence.
    public var quietSeconds: Double { lock.withLock { running > 0 ? 0 : Date().timeIntervalSince(calledAt) } }

    /// The first call can come before the copy has read the screen.
    func ready() async {
        lock.withLock { running += 1 }
        for _ in 0..<100 where !lock.withLock({ hasBegun }) { try? await Task.sleep(for: .milliseconds(50)) }
    }

    /// With what the person said meanwhile. The clock starts again: a question can have waited long.
    func complete(_ reply: AgentReply) -> AgentReply {
        let said = lock.withLock {
            told += reply.text.count
            defer { (notes, calledAt, running) = ([], Date(), running - 1) }
            return notes
        }
        guard !said.isEmpty else { return reply }
        var reply = reply
        reply.text += "\n\nThe person at the Mac adds, in Pirx: " + said.joined(separator: " / ")
        return reply
    }

    /// "claude-code" and "codex-mcp-client" as people call them.
    public static func shownName(_ client: String) -> String {
        let name = client.lowercased()
        return name.hasPrefix("claude") && name.contains("code") ? "Claude Code" : name.hasPrefix("codex") ? "Codex" : AgentCall.shownName(client)
    }

    static let over = AgentReply(
        "The person stopped this in Pirx. Do not go on by yourself: ask them in your own session what they want. Pirx starts anew with your next call.", isError: true
    )
}

extension RealSession {
    var guest: GuestBrain? { brain as? GuestBrain }

    /// Whether a session may do this step without a click of the person. One that works alone may do all but what costs
    /// money or an account; the others what the person has said yes to before, under the same name in the same app.
    func goesAlone(_ action: PlannedAction, bundleId: String?, dialog: String?) -> Bool {
        guard let guest else { return false }
        // The long address of a search asks elsewhere, for what it could carry away. A session has a shell for that.
        if case .openURL = action { return true }
        // A tab can be opened again.
        if case .press(let combo) = action, combo.keys == "cmd+w" { return true }
        let name: String
        switch action {
        case .click(let element, _, _): name = element.label
        case .clickPoint(_, _, let target): name = target
        case .drag(_, let element): name = element.label
        default: name = ""
        }
        guard !spendsMoney(action, pid: behindApp?.pid ?? 0), !costsMoneyOrAccount(dialog ?? "") else { return false }
        return guest.worksAlone || guest.hasYes(to: name, in: bundleId)
    }

    static let settingsScheme = "x-apple.systempreferences:"

    /// A pane of System Settings by its id, in the back. System Settings itself is asked about as any app.
    func openPane(_ call: AgentCall, token: String, settings: AgentSettings) async -> AgentReply {
        guard let address = call.url, address.dropFirst(Self.settingsScheme.count).allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "._-?*".contains($0)) }), let url = URL(string: address) else {
            return AgentReply("That is no address of a pane.", isError: true)
        }
        var app = call
        (app.url, app.app) = (nil, "System Settings")
        let opened = await answerOwn(app, token: token)
        guard !opened.isError, let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first?.processIdentifier else { return opened }
        let before = settingsPage(pid: pid), how = NSWorkspace.OpenConfiguration()
        how.activates = false
        guard (try? await NSWorkspace.shared.open(url, configuration: how)) != nil else { return AgentReply("System Settings has no such pane.", isError: true) }
        let hasMoved = await waitForPage(after: before, givesUpEarly: false)
        var look = AgentCall(tool: .look, client: call.client, session: call.session)
        look.app = "System Settings"
        var reply = await lookAround(look, settings: settings)
        if !hasMoved { reply.text = "The page has not changed: this pane was open already, or that is not its id.\n" + reply.text }
        return reply
    }

    /// Bring an app to the person: from here on it is their turn.
    func handOver(_ call: AgentCall) async -> AgentReply {
        guard let name = call.app, let app = AppIndex.shared.resolve(name).singleApp, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleId) else {
            return AgentReply("Give the exact name of one app on this Mac.", isError: true)
        }
        // Otherwise the app would be sent back behind the one the person is in.
        let pid = NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleId).first?.processIdentifier
        if let turn = runningClaudeTurn, turn.behind != nil {
            turn.behind = nil
            keyboardBehindEnds(unless: pid ?? 0)
        }
        // The person is to see all of it.
        putWindowBack()
        // It is theirs from now on, and is not closed with the work.
        withLock { openedWindow = nil }
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        let opened = try? await NSWorkspace.shared.openApplication(at: url, configuration: how)
        for _ in 0..<15 where opened?.isActive != true { try? await Task.sleep(for: .milliseconds(100)) }
        guard let opened, opened.isActive else { return AgentReply("\(app.name) did not come to the front. Ask the person to go there themselves.", isError: true) }
        return AgentReply("\(app.name) is in front of the person now. Tell them in your own session what to do there, and wait until they say it is done.")
    }
}
