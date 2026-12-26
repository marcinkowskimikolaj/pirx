import AppKit
import PirxCore
import SwiftUI

/// Wygląd okna Pirxa według wzoru właściciela: szare tło, biały uniesiony
/// panel, białe karty z cienką obwódką i jeden pomarańczowy akcent.
enum Look {
    static let back = Color(hex: 0xEDEDED), panel = Color.white, control = Color(hex: 0xF9F9FB), strip = Color(hex: 0xF3F2F7)
    static let ink = Color(hex: 0x14142B), nav = Color(hex: 0x2B2B33), muted = Color(hex: 0x6B6B74)
    static let border = Color(hex: 0xE9E9EC), borderStrong = Color(hex: 0xDCDCDF), divider = Color(hex: 0xF3F3F5)
    static let primary = Color(hex: 0xC2501F), primaryEdge = Color(hex: 0xA6491A)
    static let orange = Color(hex: 0xE25E2D), orangeFrom = Color(hex: 0xF19B71), hatch = Color(hex: 0xDAD9DF), track = Color(hex: 0xF1F0F6)

    /// Pliki leżą w aplikacji, a przy pracy nad kodem w repozytorium.
    private static func file(_ name: String, _ folder: String) -> URL {
        let inside = Bundle.main.resourceURL?.appendingPathComponent("\(folder)/\(name)")
        if let inside, FileManager.default.fileExists(atPath: inside.path) { return inside }
        return repoRoot().appendingPathComponent("assets/\(folder)/\(name)")
    }

    private static let loadFonts: Void = {
        for name in ["DMSans", "DMMono-Regular", "DMMono-Medium"] { CTFontManagerRegisterFontsForURL(file("\(name).ttf", "font") as CFURL, .process, nil) }
    }()

    @MainActor static let appIcon: NSImage = Bundle.main.bundleIdentifier == nil
        ? NSImage(contentsOf: file("pirx.png", "ikona")).map { image in
            NSImage(size: NSSize(width: 64, height: 64), flipped: false) { box in
                NSBezierPath(roundedRect: box, xRadius: 15, yRadius: 15).addClip()
                image.draw(in: box)
                return true
            }
        } ?? NSImage() : NSApp.applicationIconImage

    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        _ = loadFonts
        return .custom("DM Sans", fixedSize: size).weight(weight)
    }

    static func mono(_ size: CGFloat) -> Font {
        _ = loadFonts
        return .custom("DM Mono", fixedSize: size).weight(.medium)
    }

    @MainActor private static var images: [String: NSImage] = [:]
    @MainActor static func image(_ name: String) -> NSImage {
        if let known = images[name] { return known }
        let image = NSImage(contentsOf: file("\(name).svg", "ikony")) ?? NSImage()
        image.isTemplate = !name.hasSuffix("-color")
        images[name] = image
        return image
    }
}

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

/// Ikona z biblioteki Lucide albo logo narzędzia.
struct Icon: View {
    var name: String
    var size: CGFloat = 17
    var body: some View { Image(nsImage: Look.image(name)).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true) }
}

/// Logo w małym kafelku: narzędzie poznaje się po znaku, nie po nazwie.
struct Logo: View {
    enum Mark: Equatable { case svg(String), app(String) }
    var mark: Mark
    var size: CGFloat = 32

    var body: some View {
        Group {
            switch mark {
            case .svg(let name): Icon(name: name, size: size * 0.6).foregroundStyle(Look.ink)
            case .app(let id):
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().scaledToFit().padding(size * 0.06)
                } else { Icon(name: "square-terminal", size: size * 0.55).foregroundStyle(Look.muted) }
            }
        }
        .frame(width: size, height: size).background(Look.control, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).strokeBorder(Look.border))
        .accessibilityHidden(true)
    }
}

struct PirxButton: ButtonStyle {
    var isMain = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovers = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Look.sans(13, .medium)).lineLimit(1).fixedSize().foregroundStyle(isMain ? .white : Look.ink)
            .padding(.horizontal, 12).frame(height: 32)
            .background(isMain ? Look.primary.mix(with: .black, by: hovers ? 0.1 : 0) : hovers ? Look.strip : Look.control, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(isMain ? Look.primaryEdge : Look.borderStrong))
            .shadow(color: Look.ink.opacity(0.05), radius: 1, y: 1)
            .opacity(!isEnabled ? 0.5 : configuration.isPressed ? 0.8 : 1).contentShape(Rectangle()).onHover { hovers = $0 }
    }
}

extension ButtonStyle where Self == PirxButton {
    static var pirx: PirxButton { PirxButton() }
    static var pirxMain: PirxButton { PirxButton(isMain: true) }
}

/// Czynność drugorzędna w wierszu: sam napis, tło dopiero pod myszą.
struct PirxQuietButton: ButtonStyle {
    @State private var hovers = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Look.sans(13, .medium)).lineLimit(1).fixedSize().foregroundStyle(hovers ? Look.ink : Look.muted)
            .padding(.horizontal, 8).frame(height: 32)
            .background(hovers ? Look.strip : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1).contentShape(Rectangle()).onHover { hovers = $0 }
    }
}

extension ButtonStyle where Self == PirxQuietButton {
    static var pirxQuiet: PirxQuietButton { PirxQuietButton() }
}

/// Napis z ikoną po prawej, jak w głównych przyciskach wzoru.
struct ButtonText: View {
    var text: String
    var icon: String
    var body: some View { HStack(spacing: 8) { Text(text); Icon(name: icon, size: 14) } }
}

struct PirxSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule().fill(configuration.isOn ? Look.primary : Look.borderStrong).frame(width: 36, height: 21)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).frame(width: 16, height: 16).padding(2.5).shadow(color: .black.opacity(0.18), radius: 1, y: 1)
                    }
                    .animation(.easeOut(duration: 0.15), value: configuration.isOn).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

struct Pill: View {
    enum Tone { case good, plain, bad, accent }
    var text: String
    var tone = Tone.plain
    var hasDot = true

    var body: some View {
        let (ink, back): (Color, Color) = switch tone {
        case .good: (Color(hex: 0x24603A), Color(hex: 0xE5F6E9))
        case .plain: (Color(hex: 0x3A3A40), Color(hex: 0xF2F2F4))
        case .bad: (Color(hex: 0xB42318), Color(hex: 0xFCE9E7))
        case .accent: (Color(hex: 0xC2410C), Color(hex: 0xFDEDE4))
        }
        HStack(spacing: 4) {
            if hasDot { Circle().fill(ink).frame(width: 5, height: 5) }
            Text(text)
        }
        .font(Look.sans(12, .medium)).foregroundStyle(ink).padding(.horizontal, 8).frame(height: 22)
        .background(back, in: RoundedRectangle(cornerRadius: 4, style: .continuous)).fixedSize()
    }
}

/// Biała karta z tytułem i cienką obwódką.
struct Card<Trailing: View, Content: View>: View {
    var title: String
    var detail: String?
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Look.sans(15, .semibold)).foregroundStyle(Look.ink).accessibilityAddTraits(.isHeader)
                    if let detail { Text(detail).font(Look.sans(12)).foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 12)
                trailing
            }
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 12)
            content
        }
        .padding(.bottom, 8).frame(maxWidth: .infinity, alignment: .leading).background(Look.panel, in: shape)
        .overlay(shape.strokeBorder(Look.border)).shadow(color: Look.ink.opacity(0.05), radius: 1, y: 1)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }
}

extension Card where Trailing == EmptyView {
    init(_ title: String, _ detail: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, detail: detail, trailing: { EmptyView() }, content: content)
    }
}

struct RowLine: View { var body: some View { Look.divider.frame(height: 1) } }

/// Wiersz karty: znak, nazwa z faktem pod spodem, a po prawej stan i działanie.
struct Row<Trailing: View>: View {
    var logo: Logo.Mark?
    var name: String
    var detail: String?
    var isFirst = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            if !isFirst { RowLine() }
            HStack(spacing: 12) {
                if let logo { Logo(mark: logo) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(Look.sans(13, .medium)).foregroundStyle(Look.ink)
                    if let detail { Text(detail).font(Look.sans(12)).foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                trailing
            }
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 20)
    }
}

/// Kilka możliwości w szarej ramce, wybrana na białej pastylce.
struct Segments<Value: Hashable>: View {
    var options: [(value: Value, name: String)]
    @Binding var selection: Value
    @Namespace private var space

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button { withAnimation(.easeOut(duration: 0.16)) { selection = option.value } } label: {
                    Text(option.name).font(Look.sans(13, isOn ? .medium : .regular)).foregroundStyle(isOn ? Look.ink : Look.muted)
                        .padding(.horizontal, 12).frame(height: 28)
                        .background {
                            if isOn {
                                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white).shadow(color: Look.ink.opacity(0.1), radius: 1, y: 1)
                                    .matchedGeometryEffect(id: "wybrane", in: space)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3).background(Look.strip, in: RoundedRectangle(cornerRadius: 10, style: .continuous)).fixedSize()
    }
}

/// Pasek postępu ze wzoru: pełna część z uchwytem, reszta kreskowana.
struct Progress: View {
    var part: Double

    var body: some View {
        GeometryReader { space in
            let done = max(6, space.size.width * min(max(part, 0), 1))
            ZStack(alignment: .leading) {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Look.track))
                    var lines = Path()
                    for x in stride(from: -size.height, to: size.width, by: 4) {
                        lines.move(to: CGPoint(x: x, y: size.height))
                        lines.addLine(to: CGPoint(x: x + size.height, y: 0))
                    }
                    context.stroke(lines, with: .color(Look.hatch), lineWidth: 1)
                }
                .clipShape(Capsule())
                Capsule().fill(LinearGradient(colors: [Look.orangeFrom, Look.orange], startPoint: .leading, endPoint: .trailing)).frame(width: done)
                RoundedRectangle(cornerRadius: 2).fill(.white).strokeBorder(Look.orange, lineWidth: 1.5).frame(width: 5, height: 13).offset(x: done - 3)
            }
        }
        .frame(height: 8)
    }
}

struct Field: View {
    var label: String
    var prompt: String
    @Binding var text: String
    /// W formularzu nazwa pola zostaje widoczna, gdy jest już wypełnione.
    var showsLabel = false
    var lines: ClosedRange<Int> = 1...1
    /// Hasło albo klucz: widać same kropki.
    var isSecret = false
    @FocusState private var isFocused: Bool

    var body: some View {
        if showsLabel {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(Look.sans(12, .medium)).foregroundStyle(Look.muted).accessibilityHidden(true)
                input
            }
        } else { input }
    }

    private var input: some View {
        Group {
            if isSecret { SecureField(label, text: $text, prompt: Text(prompt).foregroundStyle(Look.muted)) } else {
                TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(Look.muted), axis: lines.upperBound > 1 ? .vertical : .horizontal)
            }
        }
            .textFieldStyle(.plain).font(Look.sans(13)).foregroundStyle(Look.ink).lineLimit(lines).labelsHidden().accessibilityLabel(label).focused($isFocused)
            .padding(.horizontal, 12).padding(.vertical, 8).background(Look.control, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(isFocused ? Look.orange : Look.borderStrong, lineWidth: isFocused ? 1.5 : 1))
    }
}

/// Pusta strona mówi, co tu będzie i od czego zacząć.
struct EmptyState<Action: View>: View {
    var icon: String
    var title: String
    var text: String
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 12) {
            Icon(name: icon, size: 24).foregroundStyle(Look.primary).frame(width: 48, height: 48).background(Look.primary.opacity(0.08), in: Circle())
            VStack(spacing: 4) {
                Text(title).font(Look.sans(15, .semibold)).foregroundStyle(Look.ink)
                Text(text).font(Look.sans(13)).foregroundStyle(Look.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 380)
            }
            action
        }
        .padding(.vertical, 32).padding(.horizontal, 24).frame(maxWidth: .infinity)
    }
}

/// Skrót tak, jak wygląda na klawiaturze.
struct Keys: View {
    var text: String
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(text.split(separator: " ").enumerated()), id: \.offset) { _, key in
                Text(key).font(Look.sans(12, .medium)).foregroundStyle(Look.nav).padding(.horizontal, 8).frame(minWidth: 24).frame(height: 24)
                    .background(.white, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Look.borderStrong)).shadow(color: Look.ink.opacity(0.08), radius: 0, y: 1)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
}
