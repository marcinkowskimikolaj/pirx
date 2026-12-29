import AppKit
import PirxCore
import PirxSession
import SwiftUI

/// Zaznaczenia na ekranie: „tu kliknij”. Nie przechwytują myszy, idą za swoim
/// przyciskiem, gdy okno się przesunie, i znikają razem z nim albo po kliknięciu.
@MainActor
final class Marks {
    private struct Mark {
        var ring: NSPanel, note: NSPanel?
        var spot: CGRect
        var ref: AXRef?
    }
    private var marks: [Mark] = []
    private var monitor: Any?
    private var following: Timer?
    /// Zajęte miejsca: pole poleceń ma ich nie zasłaniać.
    var places: [CGRect] { marks.map(\.spot) + marks.compactMap { $0.note?.frame } }
    var changed: () -> Void = {}

    /// `frame` liczy się od lewego górnego rogu głównego ekranu.
    func show(_ frame: CGRect, _ note: String, following ref: AXRef? = nil) {
        let spot = Self.spot(frame)
        let ring = Self.panel(NSHostingView(rootView: MarkRing()), at: spot)
        var mark = Mark(ring: ring, note: nil, spot: spot, ref: ref)
        if !note.isEmpty {
            let label = NSHostingView(rootView: MarkNote(note))
            mark.note = Self.panel(label, at: Self.notePlace(label.fittingSize, next: spot, on: Self.screen(of: spot), avoiding: places))
        }
        marks.append(mark)
        if monitor == nil {
            monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in MainActor.assumeIsolated { self?.clear() } }
        }
        if following == nil {
            following = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }
        }
        changed()
    }

    private var numbers: [NSPanel] = []
    /// Numer przy każdym przycisku, w jednym oknie na ekran: osobne okna dla stu numerów byłyby za ciężkie.
    func showNumbers(_ all: [(number: Int, frame: CGRect)]) {
        clear()
        for screen in NSScreen.screens {
            let here = all.map { ($0.number, Self.spot($0.frame).insetBy(dx: 5, dy: 5)) }.filter { screen.frame.contains(CGPoint(x: $0.1.midX, y: $0.1.midY)) }
                .map { (number: $0.0, place: CGPoint(x: $0.1.minX - screen.frame.minX, y: screen.frame.maxY - $0.1.maxY)) }
            if !here.isEmpty { numbers.append(Self.panel(NSHostingView(rootView: NumberTags(tags: here)), at: screen.frame)) }
        }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .scrollWheel]) { [weak self] _ in MainActor.assumeIsolated { self?.clear() } }
    }

    /// Przycisk się przesunął albo zniknął.
    private func follow() {
        var moved = false
        marks = marks.compactMap { mark in
            guard let ref = mark.ref else { return mark }
            guard let frame = AXActions.frame(of: ref) else {
                mark.ring.orderOut(nil)
                mark.note?.orderOut(nil)
                moved = true
                return nil
            }
            var mark = mark
            let spot = Self.spot(frame)
            guard spot != mark.spot else { return mark }
            moved = true
            mark.ring.setFrame(spot, display: true)
            if let note = mark.note { note.setFrame(Self.notePlace(note.frame.size, next: spot, on: Self.screen(of: spot)), display: true) }
            mark.spot = spot
            return mark
        }
        if moved { changed() }
    }

    func clear() {
        for mark in marks {
            mark.ring.orderOut(nil)
            mark.note?.orderOut(nil)
        }
        numbers.forEach { $0.orderOut(nil) }
        numbers = []
        marks = []
        following?.invalidate()
        following = nil
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        changed()
    }

    private static func spot(_ frame: CGRect) -> CGRect {
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        return CGRect(x: frame.minX, y: top - frame.maxY, width: frame.width, height: frame.height).insetBy(dx: -5, dy: -5)
    }
    private static func screen(of spot: CGRect) -> CGRect {
        (NSScreen.screens.first { $0.frame.intersects(spot) } ?? NSScreen.main)?.visibleFrame ?? spot
    }

    /// Pod zaznaczeniem, a gdy tam nie ma miejsca, nad nim; zawsze cały na
    /// ekranie i, póki się da, obok tego, co już tam jest.
    static func notePlace(_ size: CGSize, next spot: CGRect, on screen: CGRect, avoiding taken: [CGRect] = []) -> CGRect {
        let below = spot.minY - 6 - size.height
        let y = below >= screen.minY ? below : min(spot.maxY + 6, screen.maxY - size.height)
        let x = min(max(spot.midX - size.width / 2, screen.minX + 6), screen.maxX - size.width - 6)
        let place = CGRect(x: x, y: y, width: size.width, height: size.height)
        let step = size.height + 6
        return (0..<12).lazy.map { place.offsetBy(dx: 0, dy: -CGFloat($0) * step) }
            .first { free in screen.contains(free) && !taken.contains { $0.intersects(free) } } ?? place
    }

    private static func panel(_ view: NSView, at frame: CGRect) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = view
        panel.orderFrontRegardless()
        return panel
    }
}

private struct MarkRing: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 3)
            .accessibilityHidden(true)
    }
}

struct NumberTags: View {
    var tags: [(number: Int, place: CGPoint)]
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(tags, id: \.number) { tag in
                Text("\(tag.number)").font(.system(size: 11, weight: .bold)).monospacedDigit().foregroundStyle(.white)
                    .padding(.horizontal, 4).frame(minWidth: 17, minHeight: 16)
                    .background(Color(red: 0.06, green: 0.09, blue: 0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.white.opacity(0.85), lineWidth: 1))
                    .offset(x: max(0, tag.place.x - 7), y: max(0, tag.place.y - 6))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).accessibilityHidden(true)
    }
}

struct MarkNote: View {
    /// „2. Kliknij Zapisz”: numer staje się znaczkiem.
    let number: String?
    let text: String

    init(_ note: String) {
        let parts = note.wholeMatch(of: /(\d{1,2})[.)]\s*(.*)/.dotMatchesNewlines())
        (number, text) = (parts.map { String($0.output.1) }, parts.map { String($0.output.2) } ?? note)
    }

    private static func width(_ text: String) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium)]).width) + 2
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            if let number {
                Text(number).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(Color(red: 0.06, green: 0.09, blue: 0.16))
                    .frame(minWidth: 19, minHeight: 19).background(.white, in: Circle())
            }
            if !text.isEmpty {
                Text(text).font(.system(size: 13, weight: .medium)).foregroundStyle(.white).lineLimit(4)
                    .frame(width: min(Self.width(text), 240), alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }
        }
        .fixedSize()
        .padding(.leading, number == nil ? 10 : 6).padding(.trailing, text.isEmpty ? 6 : 10).padding(.vertical, 6)
        .background(Color(red: 0.06, green: 0.09, blue: 0.16), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .ignore).accessibilityLabel(number.map { L("Krok \($0). \(text)") } ?? text)
    }
}
