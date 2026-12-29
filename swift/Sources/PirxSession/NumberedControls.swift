import AppKit
import ApplicationServices
import PirxCore

/// The numbers the person sees now.
struct NumberedControls: Sendable { var pid: Int32, app: String, controls: [Element] }

extension RealSession {
    /// Number what can be clicked in the front window. Empty: there is nothing, or the app says nothing about it.
    public func numberControls() async -> [(number: Int, frame: CGRect)] {
        withLock { numbered = nil }
        let target = await TargetReader.read(excludePid: ownPid)
        guard target.pid > 0, !isOffLimitsForAgents(name: target.appName, bundleId: bundleIdentifier(pid: target.pid)),
            let tree = try? PirxCore.liveTree(excludePid: ownPid, frontPid: target.pid) else { return [] }
        let controls = Numbers.controls(in: tree.elements + Numbers.unnamed(pid: target.pid, besides: tree.elements), frame: workingWindowFrame(pid: target.pid))
        guard !controls.isEmpty else { return [] }
        BrainTrace.note("NUMERY: \(controls.count), bez nazwy \(controls.count { $0.label.isEmpty })", since: LiveClock.nowMs())
        withLock { numbered = NumberedControls(pid: target.pid, app: target.appName, controls: controls) }
        return controls.enumerated().map { ($0 + 1, CGRect(x: $1.x, y: $1.y, width: $1.width, height: $1.height)) }
    }

    /// "7" while the numbers show. The control is asked where it is now, and all questions come as with any other click.
    func decideNumbered(_ active: ActiveRequest, elements: [Element], target: TargetInfo, timings: Timings) -> Decision? {
        guard let there = withLock({ defer { numbered = nil }; return numbered }), let number = Numbers.said(in: active.info.text) else { return nil }
        guard there.controls.indices.contains(number - 1), var element = Optional(there.controls[number - 1]), let frame = element.ref.flatMap({ AXActions.frame(of: $0) }) else {
            var decision = Decision(task: active.info.text, stage: .rule, element: nil, p: 1, needsConfirmation: false, timings: timings)
            decision.actions = [.answer(text: L("Nie ma już numeru \(number). Powiedz „pokaż numery” jeszcze raz."))]
            return decision
        }
        (element.x, element.y, element.width, element.height) = (frame.minX, frame.minY, frame.width, frame.height)
        var decision = pointerDecision(
            .click, task: active.info.text, control: PointedControl(element: element, kind: roleWords(element.role), appName: there.app, pid: there.pid), elements: elements,
            front: frontAppInfo(for: target), frontPid: target.pid, timings: timings, totalStarted: DispatchTime.now()
        )
        // The person sees the icon and has chosen this very one: there is nothing to ask that its name would answer.
        if element.label.isEmpty, case .click? = decision.actions.first { decision.needsConfirmation = false }
        return decision
    }
}
