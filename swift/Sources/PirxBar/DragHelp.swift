import AppKit
import PirxCore
import SwiftUI

/// macOS 27 nie dopisuje nowej aplikacji do listy „Nagrywanie ekranu”, więc trzeba ją tam przeciągnąć.
/// Ikona stoi tuż pod oknem Ustawień i znika razem z nim.
@MainActor
final class DragHelp {
    static let shared = DragHelp()
    private var panel: NSPanel?
    private var watch: Task<Void, Never>?

    /// Otwórz właściwą listę i podsuń ikonę.
    func askForPictures() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        show { CGPreflightScreenCaptureAccess() }
    }

    func show(granted: @escaping () -> Bool) {
        close()
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 96), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        (panel.isOpaque, panel.backgroundColor, panel.hasShadow, panel.level, panel.isReleasedWhenClosed) = (false, .clear, true, .floating, false)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: DragHelpView { [weak self] in self?.close() })
        self.panel = panel
        watch = Task { [weak self] in
            var misses = 0
            // Ustawienia otwierają się do kilku sekund, a potem ktoś może je przesunąć.
            while !Task.isCancelled, misses < 16, !granted() {
                if let frame = Self.settingsFrame() {
                    misses = 0
                    self?.place(under: frame)
                } else { misses += self?.panel?.isVisible == true ? 4 : 1 }
                try? await Task.sleep(for: .milliseconds(400))
            }
            if !Task.isCancelled { self?.close() }
        }
    }

    func close() {
        watch?.cancel()
        panel?.orderOut(nil)
        (watch, panel) = (nil, nil)
    }

    private func place(under frame: CGRect) {
        guard let panel, let main = NSScreen.screens.first else { return }
        // Okna mają początek u góry ekranu, panele u dołu.
        let top = main.frame.height - frame.maxY, size = panel.frame.size
        let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: frame.midX, y: main.frame.height - frame.midY)) } ?? main
        let y = max(top - size.height - 10, screen.visibleFrame.minY + 10)
        let place = NSPoint(x: frame.midX - size.width / 2, y: y)
        if panel.frame.origin != place { panel.setFrameOrigin(place) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    /// Położenie okien i ich właściciela widać bez żadnej zgody.
    private static func settingsFrame() -> CGRect? {
        guard let settings = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first else { return nil }
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.lazy.filter { $0[kCGWindowOwnerPID as String] as? pid_t == settings.processIdentifier && $0[kCGWindowLayer as String] as? Int == 0 }
            .compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }.first { $0.width > 400 && $0.height > 300 }
    }
}

private struct DragHelpView: View {
    var close: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            DraggedApp().frame(width: 60, height: 60).accessibilityLabel("Pirx")
            VStack(alignment: .leading, spacing: 3) {
                Text(L("Przeciągnij Pirxa na listę powyżej")).font(Look.sans(15, .semibold)).foregroundStyle(Look.ink)
                Text(L("Złap ikonę i upuść ją między aplikacjami")).font(Look.sans(12)).foregroundStyle(Look.muted)
            }
            Spacer(minLength: 0)
            Button { close() } label: { Icon(name: "x", size: 14) }.buttonStyle(.pirxQuiet).accessibilityLabel(L("Zamknij"))
        }
        .padding(.horizontal, 16).frame(width: 420, height: 96)
        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Look.orange.opacity(0.5), lineWidth: 1.5))
        .environment(\.colorScheme, .light)
    }
}

/// Ikona, która przy przeciąganiu jest plikiem aplikacji, jak w Finderze.
private struct DraggedApp: NSViewRepresentable {
    func makeNSView(context: Context) -> Source { Source() }
    func updateNSView(_ view: Source, context: Context) {}

    final class Source: NSView, NSDraggingSource {
        private let icon = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        override func draw(_ dirtyRect: NSRect) { icon.draw(in: bounds) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func mouseDown(with event: NSEvent) {
            let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
            item.setDraggingFrame(bounds, contents: icon)
            beginDraggingSession(with: [item], event: event, source: self)
        }
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { [.copy, .link, .generic] }
    }
}
