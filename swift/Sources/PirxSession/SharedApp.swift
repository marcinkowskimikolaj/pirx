import AppKit
import Foundation
import PirxCore

/// Copies of Pirx work beside each other, often in one browser, and an app has one window that gets the keys: the letters of one
/// would land in the page of the other. So a call that acts has the app for itself, and the other copy waits for it.
/// The lock is a file of the system: it is free again even when a copy ends in the middle.
final class SharedApp: @unchecked Sendable {
    private let lock = NSLock()
    private var file: Int32 = -1, depth = 0, pid: Int32 = 0
    static let me = "\(copySlot ?? 0)"

    private static func path(_ pid: Int32) -> String {
        dataFolder.appendingPathComponent("kolej-\(NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "\(pid)").lock").path
    }

    /// Whether the last call in this app came from another copy.
    static func isWithAnother(_ pid: Int32) -> Bool {
        guard let last = try? String(contentsOfFile: path(pid), encoding: .utf8), !last.isEmpty else { return false }
        return last != me
    }

    enum Taken { case ours, afterAnother, busy }

    /// Waits for another copy, but not forever. One app at a time: with a step into the next one the first is free.
    func take(_ pid: Int32, while goesOn: () -> Bool = { true }) async -> Taken {
        lock.withLock {
            depth += 1
            if self.pid != pid, file >= 0 {
                close(file)
                file = -1
            }
            self.pid = pid
        }
        return await hold(pid, while: goesOn)
    }

    private func hold(_ pid: Int32, while goesOn: () -> Bool) async -> Taken {
        guard lock.withLock({ file < 0 }) else { return .ours }
        let new = open(Self.path(pid), O_RDWR | O_CREAT | O_CLOEXEC, 0o600), began = LiveClock.nowMs()
        // A full disk is no reason to stop working.
        guard new >= 0 else { return .ours }
        while flock(new, LOCK_EX | LOCK_NB) != 0 {
            guard goesOn(), !Task.isCancelled, LiveClock.nowMs() - began < 40_000, lock.withLock({ file < 0 }) else {
                close(new)
                return lock.withLock { file < 0 } ? .busy : .ours
            }
            try? await Task.sleep(for: .milliseconds(40))
        }
        let others = Self.isWithAnother(pid)
        ftruncate(new, 0)
        _ = Self.me.withCString { pwrite(new, $0, strlen($0), 0) }
        let isLate = lock.withLock {
            guard depth > 0, file < 0 else { return true }
            file = new
            return false
        }
        if isLate { close(new) }
        return others ? .afterAnother : .ours
    }

    /// While the person is asked, or the work only waits, the other copy goes on.
    func pause() {
        lock.withLock {
            if file >= 0 { close(file) }
            file = -1
        }
    }

    func resume() async -> Taken {
        guard let app = lock.withLock({ depth > 0 && file < 0 ? pid : nil }) else { return .ours }
        return await hold(app, while: { true })
    }

    func leave() {
        lock.withLock {
            depth -= 1
            guard depth <= 0 else { return }
            depth = 0
            if file >= 0 { close(file) }
            file = -1
        }
    }
}

extension RealSession {
    static let appIsBusy = "Not done: another session is working in this app just now. Try again in a moment."

    /// Have the app for this one piece of work, balanced by `sharedApp.leave()`. False: another copy did not let go of it, and nothing is to be left.
    func takeApp(_ pid: Int32) async -> Bool {
        let turn = runningClaudeTurn
        switch await sharedApp.take(pid, while: { turn?.ended != true }) {
        case .ours: return true
        case .afterAnother:
            forgetStepStart()
            return true
        case .busy:
            sharedApp.leave()
            return false
        }
    }
    /// What comes after a pause can type at once, so it waits until the app is free: the other copy ends its call, or itself.
    func goOnInApp() async {
        let turn = runningClaudeTurn
        while turn?.ended != true, !Task.isCancelled {
            switch await sharedApp.resume() {
            case .ours: return
            case .afterAnother: return forgetStepStart()
            case .busy: continue
            }
        }
    }
    /// What changed in the app since our last step is the work of another copy, so it leads nowhere.
    private func forgetStepStart() { withLock { stepStart = nil } }

    /// The app a call is going to act in, when it runs.
    func appToTake(for call: AgentCall) -> Int32? {
        func running(_ id: String?) -> Int32? { id.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first?.processIdentifier } }
        // The next address goes into the window of the work, whatever app it is in just now.
        if call.tool == .open, call.url != nil, call.app == nil, let own = withLock({ openedWindow }) {
            var pid: pid_t = 0
            if AXUIElementGetPid(own.element, &pid) == .success { return pid }
        }
        if let name = call.app { return running(AppIndex.shared.resolve(name).singleApp?.bundleId) }
        if call.tool == .open, withLock({ openedWindow }) == nil, let url = call.url.flatMap(URL.init) {
            return running(NSWorkspace.shared.urlForApplication(toOpen: url).flatMap { Bundle(url: $0)?.bundleIdentifier })
        }
        return agentMemories.memory(of: call.session).place?.pid
    }
}
