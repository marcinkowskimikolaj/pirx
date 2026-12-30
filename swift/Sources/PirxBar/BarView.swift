import PirxCore
import PirxSession
import SwiftUI

/// Co pokazuje pole. Wylicza się z migawki sesji i z tego, czy ktoś pisze.
enum BarState: Equatable {
    case input
    case working(String)
    case paused(String)
    case confirm(question: String, detail: String, yes: String, note: String?)
    case permission(app: String, opens: Bool, note: String?)
    /// Narzędzie z dodatku; `reads`: tylko czyta, więc zgoda może być na stałe.
    case consent(addOn: String, action: String, input: String, reads: Bool)
    /// Odpowiedź; `isFinal` jest fałszem, dopóki Claude jeszcze pisze.
    case answer(request: String, text: String, isError: Bool, isFinal: Bool)

    /// nil: nic do pokazania.
    init?(_ snapshot: SessionSnapshot) {
        guard let request = snapshot.request, !snapshot.dismissed else { return nil }
        let note = snapshot.statusIsError ? snapshot.statusText.map(problemWords) : nil
        if let app = snapshot.permission {
            self = .permission(app: app.name, opens: app.opens, note: note)
        } else if snapshot.confirming, let action = snapshot.proposedAction {
            self = .confirm(
                question: action.words(asking: true),
                detail: [guestName.map { L("Prosi \($0)") }, snapshot.confirmDetails.map { guestName == nil ? L("W aplikacji \($0.app)") : L("w aplikacji \($0.app)") }].compactMap { $0 }.joined(separator: ", "), yes: action.yes, note: note
            )
        } else if snapshot.paused {
            self = .paused(pauseWords(snapshot.pausedReason))
        } else if let response = snapshot.response {
            switch (response, snapshot.proposedAction) {
            case (.failed, _):
                self = .answer(request: Guide.asked(request.text), text: note ?? L("Nie udało się."), isError: true, isFinal: true)
            case (.completed, let action?) where action.kind == .answer:
                let text = Guide.clean(action.text ?? "")
                self = .answer(request: Guide.asked(request.text), text: text.isEmpty ? L("Gotowe.") : text, isError: false, isFinal: true)
            case (.completed, _):
                self = .answer(request: Guide.asked(request.text), text: L("Gotowe."), isError: false, isFinal: true)
            case (.cancelled, let action?) where action.kind == .decline || action.kind == .ask:
                // Szybkie polecenie nie wyszło; powód silnika jest po angielsku.
                self = .answer(request: Guide.asked(request.text), text: L("Nie udało się. Napisz to trochę inaczej."), isError: true, isFinal: true)
            case (.cancelled, _):
                self = .answer(request: Guide.asked(request.text), text: L("Zatrzymane."), isError: false, isFinal: true)
            }
        } else if let partial = snapshot.partialAnswer, !partial.isEmpty {
            self = .answer(request: Guide.asked(request.text), text: Guide.clean(partial), isError: false, isFinal: false)
        } else if let step = snapshot.steps.last, step.status == .current {
            // Kroki szybkich poleceń nazywają się po angielsku, więc nazwę bierzemy z czynności.
            self = .working(step.detail == "brain" ? step.title : (snapshot.performing ?? snapshot.proposedAction)?.words() ?? L("Czytam okno"))
        } else {
            self = .working(L("Myślę"))
        }
    }

    var isWorking: Bool { if case .working = self { true } else { false } }
    var takesText: Bool {
        switch self {
        case .input: true
        case .answer(_, _, _, let isFinal): isFinal
        default: false
        }
    }
}

@MainActor
final class BarModel: ObservableObject {
    @Published var state = BarState.input
    @Published var text = ""
    /// Rośnie, gdy pole ma dostać kursor.
    @Published var focusRequests = 0
    @Published var voice = VoiceInput.Phase.off
    /// Praca trwa, a człowiek coś do niej dopowiada.
    @Published var isAdding = false
    var add: () -> Void = {}
    /// Pod polem: nowe miejsce do poznania albo gotowa mapa do zatwierdzenia.
    @Published var offer: Offer?
    enum Offer: Equatable { case learn(AppPlace), keep(AppMap), other(BrainKind, RealSession.Unfinished), go(String) }
    var answerOffer: (Bool) -> Void = { _ in }
    /// Ostatni krok da się cofnąć.
    @Published var canUndo = false
    var undo: () -> Void = {}
    /// Ktoś czyta: pole nie chowa się samo.
    var isHovered = false
    /// Jest program, który da się uruchomić stąd.
    @Published var canListen = false
    @Published var voiceHint: String?
    /// Pytanie będzie o obrysowany fragment ekranu.
    @Published var hasFragment = false
    var toggleVoice: () -> Void = {}
    var textChanged: (String) -> Void = { _ in }
    /// Poprzednie (true) albo następne polecenie.
    var recall: (Bool) -> Void = { _ in }
    var submit: (String) -> Void = { _ in }
    var stop: () -> Void = {}
    var close: () -> Void = {}
    var resume: () -> Void = {}
    var confirm: () -> Void = {}
    var permit: (PermissionAnswer) -> Void = { _ in }
    var resized: (CGSize) -> Void = { _ in }
}

struct BarView: View {
    static let width: CGFloat = 440
    @ObservedObject var model: BarModel
    @State private var copied = false

    var body: some View {
        content
            .font(.system(size: 14))
            .frame(width: Self.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.primary.opacity(0.12), lineWidth: 0.5))
            .onHover { model.isHovered = $0 }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { model.resized($0) }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .input:
            VStack(spacing: 0) {
                RequestField(model: model, placeholder: L("Co zrobić?")).font(.system(size: 17)).padding(.horizontal, 18).padding(.vertical, 14)
                offer
            }
        case .working(let what):
            VStack(alignment: .leading, spacing: 0) {
                line(model.isAdding ? L("Czekam na Ciebie") : what, working: !model.isAdding) {
                    if !model.isAdding { QuietButton(L("Dopowiedz"), action: model.add) }
                    QuietButton(L("Zatrzymaj"), action: model.stop)
                }
                if model.isAdding { RequestField(model: model, placeholder: L("Dopowiedz albo zmień")).padding(.horizontal, 18).padding(.bottom, 13) }
            }
        case .paused(let why):
            line(why, working: false) {
                QuietButton(L("Wznów"), action: model.resume)
                QuietButton(L("Zatrzymaj"), action: model.stop)
            }
        case .confirm(let question, let detail, let yes, let note):
            asking(question, detail, note) {
                RealClickButton(title: yes, prominent: true, action: model.confirm)
                FilledButton(L("Nie"), action: model.stop)
            }
        case .permission(let app, let opens, let note):
            asking(
                opens ? L("Otworzyć \(app) i tam działać?") : L("Klikać i pisać w aplikacji \(app)?"),
                (guestName.map { L("Prosi \($0). ") } ?? "") + L("Przed wysłaniem, usunięciem i zakupem i tak zapytam."), note
            ) {
                RealClickButton(title: L("Zawsze"), prominent: true) { model.permit(.always) }
                RealClickButton(title: L("Tylko teraz"), prominent: false) { model.permit(.once) }
                FilledButton(L("Nie"), action: model.stop)
            }
        case .consent(let addOn, let action, let input, let reads):
            let own = addOn == "pliki" ? L("Wybrać ten plik?") : addOn == "polecenia" ? L("Zapisać tę pracę jako polecenie?") : addOn == "pirx" ? L("To długie zadanie. Iść dalej?") : addOn == "sejf" ? ["zaloguj": L("Zalogować na tym koncie?"), "zaloz": L("Założyć konto?"), "kod": L("Wpisać kod?")][action] : nil
            asking(
                own ?? (action == "skrypt" ? L("Wykonać to w aplikacji \(addOn)?") : reads ? L("Odczytać z dodatku \(addOn)?") : L("Użyć dodatku \(addOn)?")),
                own != nil ? input : input.isEmpty ? action : action == "skrypt" ? input : "\(action)\n\(input)", nil
            ) {
                if reads { RealClickButton(title: L("Zawsze"), prominent: true) { model.permit(.always) } }
                RealClickButton(title: reads ? L("Tylko teraz") : L("Zgoda"), prominent: !reads) { model.permit(.once) }
                FilledButton(L("Nie")) { model.permit(.showOnly) }
            }
        case .answer(let request, let text, let isError, let isFinal):
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(request).font(.system(size: 12.5)).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 8)
                    if isFinal {
                        if model.canUndo { QuietButton(L("Cofnij"), action: model.undo) }
                        if !isError {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(text, forType: .string)
                                copied = true
                            } label: { Image(systemName: copied ? "checkmark" : "doc.on.doc").font(.system(size: 11)) }
                                .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(L("Kopiuj odpowiedź")).padding(.trailing, 6)
                                .onChange(of: text) { copied = false }
                        }
                        Button(action: model.close) { Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)) }
                            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(L("Zamknij"))
                    } else {
                        QuietButton(L("Zatrzymaj"), action: model.stop)
                    }
                }
                AnswerText(text: text, isError: isError, isPlain: isMap)
                // Z sesją rozmawia się w terminalu.
                if isFinal, !isMap, guestName == nil { RequestField(model: model, placeholder: L("Odpowiedz albo wpisz następne")).padding(.top, 9) }
            }
            .padding(.horizontal, 18).padding(.vertical, 13)
            if isFinal { offer }
        }
    }

    private var isMap: Bool { if case .keep = model.offer { true } else { false } }

    @ViewBuilder private var offer: some View {
        if let offer = model.offer {
            Divider().opacity(0.6)
            HStack(spacing: 4) {
                switch offer {
                case .learn(let place):
                    Text(L("Nowe miejsce: \(place.name)")).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 8)
                    QuietButton(L("Nie pytaj tu")) { model.answerOffer(false) }
                    QuietButton(L("Poznaj, ok. 30 s")) { model.answerOffer(true) }
                case .keep:
                    Text(L("Używać tej mapy przy poleceniach?"))
                    Spacer(minLength: 8)
                    QuietButton(L("Odrzuć")) { model.answerOffer(false) }
                    RealClickButton(title: L("Zachowaj"), prominent: true) { model.answerOffer(true) }
                case .go:
                    Text(L("To tylko plan. Nic jeszcze nie zrobiłem"))
                    Spacer(minLength: 8)
                    QuietButton(L("Nie")) { model.answerOffer(false) }
                    RealClickButton(title: L("Zrób to"), prominent: true) { model.answerOffer(true) }
                case .other(let kind, _):
                    // Treść okna pójdzie do innej firmy, więc decyduje człowiek.
                    Text(L("Dokończyć z: \(kind.name)? Dostanie treść okna.")).lineLimit(2)
                    Spacer(minLength: 8)
                    QuietButton(L("Nie")) { model.answerOffer(false) }
                    RealClickButton(title: L("Dokończ"), prominent: true) { model.answerOffer(true) }
                }
            }
            .font(.system(size: 12.5)).foregroundStyle(.secondary).padding(.leading, 18).padding(.trailing, 10).padding(.vertical, 7)
        }
    }

    private func line(_ text: String, working: Bool, @ViewBuilder buttons: () -> some View) -> some View {
        HStack(spacing: 10) {
            if working { Pulse() }
            Text(text).lineLimit(working ? 1 : 2).frame(maxWidth: .infinity, alignment: .leading)
            buttons()
        }
        .padding(.leading, 18).padding(.trailing, 10).padding(.vertical, 10)
    }

    private func asking(
        _ question: String, _ detail: String, _ note: String?, @ViewBuilder buttons: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(question).font(.system(size: 14, weight: .semibold)).lineLimit(9)
            Text(note ?? detail).font(.system(size: 12.5)).foregroundStyle(note == nil ? .secondary : .primary).lineLimit(30).textSelection(.enabled)
            HStack(spacing: 8, content: buttons).padding(.top, 10)
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
    }
}

/// Pole tekstowe: Enter wysyła, a dłuższy tekst (też wklejony z dyktowania) się zawija.
private struct RequestField: View {
    @ObservedObject var model: BarModel
    var placeholder: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            field
            if model.canListen {
                Button(action: model.toggleVoice) {
                    Image(systemName: model.voice == .listening ? "stop.fill" : "mic").font(.system(size: 14))
                        .foregroundStyle(model.voice == .listening ? Color.accentColor : .secondary).frame(width: 22)
                }
                .buttonStyle(.plain).disabled(model.voice == .writing)
                .accessibilityLabel(model.voice == .listening ? L("Skończ mówić") : L("Mów"))
            }
        }
    }

    private var prompt: String {
        switch model.voice {
        case .listening: L("Słucham…")
        case .writing: L("Zapisuję…")
        case .off where model.hasFragment: L("Zapytaj o fragment albo: skopiuj tekst")
        case .off: model.voiceHint.map { "\(placeholder) \($0)" } ?? placeholder
        }
    }

    private var field: some View {
        TextField(prompt, text: $model.text, axis: .vertical)
            .textFieldStyle(.plain).lineLimit(1...6).focused($focused)
            .onSubmit { model.submit(model.text) }
            .onChange(of: model.text) { model.textChanged(model.text) }
            .onKeyPress(.upArrow) { model.recall(true); return .handled }
            .onKeyPress(.downArrow) { model.recall(false); return .handled }
            .onAppear { if model.focusRequests > 0 { focused = true } }
            .onChange(of: model.focusRequests) { focused = true }
            .accessibilityLabel(L("Polecenie"))
    }
}

/// Krótka odpowiedź zajmuje tyle, ile potrzebuje; długa się przewija.
private struct AnswerText: View {
    var text: String
    var isError: Bool
    /// Mapa: dokładnie to, co się zapisze.
    var isPlain = false

    var body: some View {
        ViewThatFits(in: .vertical) {
            words
            ScrollView { words }.frame(height: isPlain ? 520 : 320)
        }
        .frame(maxHeight: isPlain ? 520 : 320)
    }

    /// Same linki [nazwa](adres) i wyróżnienia; reszta zostaje, jak jest.
    private var linked: AttributedString {
        isPlain ? AttributedString(text) : (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }

    private var words: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            if isError { Image(systemName: "exclamationmark.triangle").foregroundStyle(.secondary) }
            Text(linked).lineSpacing(2).tint(.accentColor).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct Pulse: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var dim = false

    var body: some View {
        Circle().fill(Color.accentColor).frame(width: 8, height: 8).opacity(dim ? 0.3 : 1)
            .onAppear {
                guard !still else { return }
                withAnimation(.easeInOut(duration: 0.6).repeatForever()) { dim = true }
            }
            .accessibilityHidden(true)
    }
}

private struct QuietButton: View {
    var title: String
    var action: () -> Void
    @State private var hovers = false
    init(_ title: String, action: @escaping () -> Void) { (self.title, self.action) = (title, action) }

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13)).foregroundStyle(hovers ? .primary : .secondary).padding(.horizontal, 9).padding(.vertical, 4)
                .background(.primary.opacity(hovers ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 7)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovers = $0 }
    }
}

private struct FilledButton: View {
    var title: String
    var action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { (self.title, self.action) = (title, action) }

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13)).padding(.horizontal, 15).frame(height: 30)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Przycisk zgody: działa tylko prawdziwe kliknięcie, nie kliknięcie programu.
struct RealClickButton: NSViewRepresentable {
    var title: String
    var prominent: Bool
    var action: () -> Void

    func makeNSView(context: Context) -> RealClickNSView { RealClickNSView() }
    func updateNSView(_ view: RealClickNSView, context: Context) {
        (view.title, view.prominent, view.action) = (title, prominent, action)
        view.setAccessibilityLabel(title)
        view.setAccessibilityHelp(L("Wymaga kliknięcia myszą albo gładzikiem."))
        view.needsDisplay = true
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: RealClickNSView, context: Context) -> CGSize? {
        CGSize(width: ceil((title as NSString).size(withAttributes: [.font: RealClickNSView.font]).width) + 30, height: 30)
    }
}

final class RealClickNSView: NSView {
    static let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
    /// Prawdziwe kliknięcie trafia do sesji jako dowód, zanim przycisk zadziała.
    static var clicked: (TapEvent) -> Void = { _ in }
    static var refused: () -> Void = {}
    var title = ""
    var prominent = true
    var action: () -> Void = {}

    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        (prominent ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.08)).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 9, yRadius: 9).fill()
        let look: [NSAttributedString.Key: Any] = [
            .font: Self.font, .foregroundColor: prominent ? NSColor.alternateSelectedControlTextColor : NSColor.labelColor,
        ]
        let size = (title as NSString).size(withAttributes: look)
        (title as NSString).draw(
            at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2), withAttributes: look
        )
    }

    override func mouseDown(with event: NSEvent) {
        guard let click = event.cgEvent.map({ TapEvent($0, type: $0.type) }), click.isHardware else { return Self.refused() }
        Self.clicked(click)
        action()
    }
}
