import AppKit
import PirxCore
import PirxSession
import SwiftUI

/// Pasek w rogu, gdy człowiek pokazuje pracę: co Pirx zobaczył ostatnio, i przyciski „Gotowe” oraz „Przerwij”.
@MainActor
final class LessonBar {
    @MainActor final class Model: ObservableObject {
        @Published var state = LessonWatcher.State()
    }
    private var panel: NSPanel?, watcher: LessonWatcher?
    private let model = Model()
    var isOn: Bool { watcher != nil }

    /// „Patrz, jak to robię”, "watch me".
    nonisolated static func asks(_ text: String) -> Bool {
        ["patrz jak to robie", "patrz jak ja to robie", "patrz na mnie", "naucz sie ode mnie", "nauka", "pokaze ci", "pokaze ci jak to zrobic", "nagraj moje kroki", "zapamietaj co robie",
            "watch me", "watch how i do it", "watch me do it", "learn from me", "record my steps", "let me show you"].contains(foldedWords(text).joined(separator: " "))
    }

    func start(mayWatch: @escaping @Sendable (String, String) -> Bool, done: @escaping (Lesson) -> Void) {
        cancel()
        let watcher = LessonWatcher(mayWatch: mayWatch)
        watcher.changed = { [weak self] state in Task { @MainActor in self?.model.state = state } }
        (self.watcher, model.state) = (watcher, .init())
        let view = LessonBarView(model: model, finish: { [weak self] in
            Task {
                self?.hide()
                let lesson = await watcher.stop()
                self?.watcher = nil
                done(lesson)
            }
        }, cancel: { [weak self] in self?.cancel() })
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 84), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        (panel.isOpaque, panel.backgroundColor, panel.hasShadow, panel.level, panel.isReleasedWhenClosed) = (false, .clear, true, .floating, false)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: view)
        if let area = NSScreen.main?.visibleFrame { panel.setFrameOrigin(NSPoint(x: area.maxX - 396, y: area.minY + 16)) }
        panel.orderFrontRegardless()
        self.panel = panel
        watcher.start()
    }

    func cancel() {
        watcher?.cancel()
        watcher = nil
        hide()
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}

struct LessonBarView: View {
    @ObservedObject var model: LessonBar.Model
    var finish: () -> Void, cancel: () -> Void

    private var title: String { model.state.problem == nil ? L("Patrzę. Zrób to raz") : L("Tego nie powtórzę") }
    private var detail: String {
        if let problem = model.state.problem { return problem.words }
        return model.state.count == 0 ? L("Potem kliknij „Gotowe”") : "\(model.state.count). \(model.state.last)"
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Circle().fill(Look.orange).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(title).font(Look.sans(13, .semibold)).foregroundStyle(Look.ink)
                }
                Text(detail).font(Look.sans(12)).foregroundStyle(Look.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(L("Przerwij")) { cancel() }.buttonStyle(.pirxQuiet)
            if model.state.problem == nil { Button(L("Gotowe")) { finish() }.buttonStyle(.pirxMain).disabled(model.state.count == 0 && !model.state.isWriting) }
        }
        .padding(.horizontal, 16).frame(width: 380, height: 84)
        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Look.orange.opacity(0.5), lineWidth: 1.5))
        .environment(\.colorScheme, .light)
    }
}
