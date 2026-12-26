import AppKit
import SwiftUI

/// Pole u góry ekranu, na środku, pod paskiem menu. Nie zabiera wierzchu
/// aplikacji, w której się pracuje; klawiaturę ma tylko podczas pisania.
final class BarPanel: NSPanel {
    private let host: NSHostingView<BarView>
    private var mayBeKey = false
    /// Esc w polu.
    var escaped: () -> Void = {}

    init(model: BarModel, visibleInCaptures: Bool) {
        host = FirstClickHost(rootView: BarView(model: model))
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: BarView.width, height: 50),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView], backing: .buffered, defer: true
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        sharingType = visibleInCaptures ? .readOnly : .none
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        animationBehavior = .none
        host.sizingOptions = []
        contentView = host
        model.resized = { [weak self] size in self?.fit(size) }
    }

    override var canBecomeKey: Bool { mayBeKey }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { escaped() }

    private var screenFrame = NSScreen.main?.visibleFrame ?? .zero

    /// Pokaż na ekranie, na którym jest mysz.
    func show(typing: Bool) {
        if !isVisible {
            let mouse = NSEvent.mouseLocation
            screenFrame = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame ?? screenFrame
        }
        fit(host.fittingSize)
        if typing {
            mayBeKey = true
            makeKeyAndOrderFront(nil)
        } else {
            orderFrontRegardless()
        }
    }

    func hide() {
        mayBeKey = false
        orderOut(nil)
    }

    /// Klawiatura wraca do aplikacji na wierzchu, a pole zostaje widoczne.
    func giveKeyboardBack() {
        guard isKeyWindow else { return }
        hide()
        orderFrontRegardless()
    }

    private func fit(_ size: CGSize) {
        guard size.height > 0 else { return }
        // Góra stoi w miejscu, rośnie dół.
        setFrame(Self.place(size, on: screenFrame, avoiding: avoiding), display: true)
        invalidateShadow()
    }

    /// Miejsca, których nie wolno zasłonić.
    var avoiding: [CGRect] = [] { didSet { if avoiding != oldValue { fit(frame.size) } } }

    /// U góry na środku; gdy coś tam jest zaznaczone, z boku albo niżej.
    static func place(_ size: CGSize, on screen: CGRect, avoiding taken: [CGRect]) -> CGRect {
        let top = screen.maxY - 8 - size.height
        var x = [(screen.midX - size.width / 2).rounded(), screen.minX + 8, screen.maxX - size.width - 8]
        // Zadania obok stoją w rogach, a środek należy do głównego pola.
        if let slot = Beside.slot { x = [x[slot == 1 ? 2 : 1]] }
        let below = (taken.map(\.minY).min() ?? screen.maxY) - 12 - size.height
        let places = x.map { CGPoint(x: $0, y: top) } + x.map { CGPoint(x: $0, y: below) } + x.map { CGPoint(x: $0, y: screen.minY + 8) }
        return places.map { CGRect(origin: $0, size: size) }
            .first { free in screen.contains(free) && !taken.contains { $0.insetBy(dx: -6, dy: -6).intersects(free) } }
            ?? CGRect(origin: CGPoint(x: x[0], y: top), size: size)
    }
}

/// Bez tego pierwsze kliknięcie w pole tylko by je zaznaczało.
private final class FirstClickHost: NSHostingView<BarView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Krótki pierścień w miejscu, w którym asystent klika.
@MainActor
final class ClickRing {
    private lazy var panel: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 56, height: 56), styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.sharingType = .none
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        let ring = CAShapeLayer()
        ring.path = CGPath(ellipseIn: CGRect(x: 10, y: 10, width: 36, height: 36), transform: nil)
        ring.fillColor = nil
        ring.lineWidth = 3
        ring.strokeColor = NSColor.controlAccentColor.cgColor
        panel.contentView?.wantsLayer = true
        panel.contentView?.layer?.addSublayer(ring)
        return panel
    }()

    /// `point` liczy się od lewego górnego rogu głównego ekranu.
    func show(at point: CGPoint) {
        guard let main = NSScreen.screens.first else { return }
        panel.setFrameOrigin(NSPoint(x: point.x - 28, y: main.frame.maxY - point.y - 28))
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.7
            panel.animator().alphaValue = 0
        }
    }
}
