import PirxCore
import AppKit
import PirxSession
import SwiftUI

// ---------------------------------------------------------------------------
// Pierwsze uruchomienie: pięć kroków, a przy każdym widać na żywo, czy działa.
//
// Niczego nie zakłada. Pokazuje, co jest na tym Macu, i czeka na wybór. Każdy
// krok to ta sama strona, która zostaje potem w Konfiguracji.
// ---------------------------------------------------------------------------

enum SetupStep: Int, CaseIterable, Identifiable {
    case access, brain, voice, consent, first
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .access: L("Dostęp do Maca")
        case .brain: "Model"
        case .voice: L("Głos")
        case .consent: L("O co pyta")
        case .first: L("Pierwsze zadanie")
        }
    }
    var question: String {
        switch self {
        case .access: L("Pozwól Pirxowi klikać")
        case .brain: L("Kto ma myśleć?")
        case .voice: L("Chcesz też mówić?")
        case .consent: L("Kiedy ma pytać?")
        case .first: L("Wypróbuj go teraz")
        }
    }
    var why: String {
        switch self {
        case .access: L("macOS pyta o to raz. Bez tego dostępu Pirx nie przeczyta okna ani niczego nie kliknie.")
        case .brain: L("Pirx jest rękami, a myśli model, który wybierzesz: z abonamentu, przez API albo działający na tym Macu.")
        case .voice: L("Krok do pominięcia. Pisać możesz zawsze, a głos włączysz później w Konfiguracji.")
        case .consent: L("Możesz to zmienić w każdej chwili. Wysłanie, usunięcie i zakup potwierdzasz sam niezależnie od wyboru.")
        case .first: L("Pirx działa w każdej aplikacji, a otwiera go skrót.")
        }
    }
    /// Bez tych dwóch Pirx nie działa; resztę można pominąć.
    var isNeeded: Bool { self == .access || self == .brain }
}

struct SetupView: View {
    @ObservedObject var model: SettingsModel
    private var step: SetupStep { model.setupStep }
    var finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        HStack(spacing: 0) {
            steps
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        PageTitle(title: step.question, fact: step.why)
                        content
                    }
                    .padding(32).frame(maxWidth: 760, alignment: .leading).frame(maxWidth: .infinity)
                }
                .id(step).transition(.opacity)
                footer
            }
            .background(Look.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: Look.ink.opacity(0.07), radius: 2, y: 1).padding(.vertical, 8).padding(.trailing, 8)
        }
        .font(Look.sans(13)).foregroundStyle(Look.ink).tint(Look.primary).background(Look.back).frame(minWidth: 860, minHeight: 600).ignoresSafeArea()
        .task {
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    // MARK: Kroki

    private func isDone(_ step: SetupStep) -> Bool {
        switch step {
        case .access: model.accessibility
        case .brain: if case .works = model.checks[model.prefs.brain] { true } else { model.prefs.hasChosenBrain && model.ready.contains(model.prefs.brain) && step.rawValue < self.step.rawValue }
        case .voice, .consent: step.rawValue < self.step.rawValue
        case .first: model.hasFinishedOne
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: Look.appIcon).resizable().frame(width: 28, height: 28)
                Text("Pirx").font(Look.sans(17, .semibold))
            }
            .padding(.horizontal, 8).padding(.bottom, 16)
            ForEach(SetupStep.allCases) { one in
                let isNow = one == step, isDone = isDone(one)
                Button { go(to: one) } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(isDone ? Look.primary : .white).strokeBorder(isDone || isNow ? Look.primary : Look.borderStrong, lineWidth: isNow ? 2 : 1).frame(width: 20, height: 20)
                            if isDone { Icon(name: "check", size: 12).foregroundStyle(.white) }
                        }
                        Text(one.title).font(Look.sans(13, isNow ? .medium : .regular)).foregroundStyle(isNow ? Look.ink : Look.nav)
                        Spacer()
                    }
                    .padding(.horizontal, 8).frame(height: 36)
                    .background { if isNow { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white).shadow(color: Look.ink.opacity(0.08), radius: 1, y: 1) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("\(one.title), \(isDone ? L("gotowe") : isNow ? L("teraz") : L("przed Tobą"))")
            }
            Spacer()
            Text(L("Wszystko zmienisz potem w Konfiguracji.")).font(Look.sans(12)).foregroundStyle(Look.muted).padding(.horizontal, 8).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12).padding(.top, 48).padding(.bottom, 20).frame(width: 216)
    }

    private func go(to next: SetupStep) { withAnimation(isCalm ? nil : .easeOut(duration: 0.2)) { model.setupStep = next } }

    private var footer: some View {
        HStack(spacing: 8) {
            if let note = missing ?? progress { Text(note).font(Look.sans(12)).foregroundStyle(Look.muted) }
            Spacer()
            if let back = SetupStep(rawValue: step.rawValue - 1) { Button(L("Wstecz")) { go(to: back) }.buttonStyle(.pirxQuiet) }
            if let next = SetupStep(rawValue: step.rawValue + 1) {
                Button(L("Dalej")) { go(to: next) }.buttonStyle(.pirxMain).keyboardShortcut(.defaultAction).disabled(missing != nil)
            } else {
                Button(L("Gotowe")) { finish() }.buttonStyle(.pirxMain).keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 32).frame(height: 64).overlay(alignment: .top) { Look.divider.frame(height: 1) }
    }

    /// Czego brakuje, żeby pójść dalej.
    private var missing: String? {
        switch step {
        case .access: model.accessibility ? nil : L("Czekam, aż włączysz Pirxa na liście")
        case .brain: !model.prefs.hasChosenBrain ? L("Wybierz model") : model.ready.contains(model.prefs.brain) ? nil : L("Uzupełnij wybrany model")
        default: nil
        }
    }

    /// Jak idzie próba; nie zatrzymuje nikogo.
    private var progress: String? {
        guard step == .brain else { return nil }
        return switch model.checks[model.prefs.brain] ?? .idle {
        case .running: L("Zadaję modelowi próbne pytanie")
        case .works: L("Model działa")
        case .failed: L("Model nie odpowiedział. Powód jest przy jego nazwie")
        case .idle: nil
        }
    }

    // MARK: Treść

    @ViewBuilder private var content: some View {
        switch step {
        case .access:
            Card(L("Potrzebne")) {
                Row(logo: .svg("mouse-pointer-click"), name: L("Sterowanie (Dostępność)"), detail: L("Czyta okna, klika i pisze"), isFirst: true) {
                    if model.accessibility { Pill(text: L("Włączone"), tone: .good) } else { Button(L("Włącz")) { Task { await model.permissions.requestAccessibility() } }.buttonStyle(.pirxMain) }
                }
            }
            if !model.accessibility {
                Text(L("Otworzą się Ustawienia systemowe. Włącz przełącznik przy Pirxie i wróć tutaj: ten krok zaznaczy się sam.")).font(Look.sans(12)).foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            Card(L("Do wyboru")) {
                Row(logo: .svg("eye"), name: L("Obraz okna (Nagrywanie ekranu)"), detail: L("Tylko dla rysunków, map i gier, w których nie ma tekstu do przeczytania"), isFirst: true) {
                    if model.screen { Pill(text: L("Włączone"), tone: .good) } else {
                        Button(L("Włącz")) {
                            model.permissions.requestScreenRecording()
                            model.permissions.openScreenRecordingSettings()
                        }
                        .buttonStyle(.pirx)
                    }
                }
            }
        case .brain: BrainPage(model: model, isEmbedded: true)
        case .voice: VoicePage(model: model, store: .shared, isEmbedded: true)
        case .consent: consent
        case .first: first
        }
    }

    private var consent: some View {
        VStack(spacing: 12) {
            choice(L("Pyta"), L("O każdą nową aplikację i przed wysłaniem, usunięciem albo zakupem. Dobre na początek."), model.live.policy != .always) { model.setPolicy(.ask); model.changed() }
            choice(L("Działa bez pytania"), L("Zaczyna od razu w każdej aplikacji. Przed wysłaniem, usunięciem i zakupem nadal czeka na Twoje kliknięcie."), model.live.policy == .always) { model.setPolicy(.always); model.changed() }
        }
    }

    private func choice(_ name: String, _ text: String, _ isOn: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(alignment: .top, spacing: 12) {
                Circle().fill(.white).strokeBorder(isOn ? Look.primary : Look.borderStrong, lineWidth: isOn ? 6 : 1).frame(width: 20, height: 20)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(Look.sans(15, .semibold))
                    Text(text).font(Look.sans(13)).foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(20).background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(isOn ? Look.primary : Look.border, lineWidth: isOn ? 2 : 1)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var first: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card(title: L("Naciśnij skrót i napisz, co zrobić"), detail: L("Na przykład: „otwórz Kalkulator i policz 17 procent z 340”"), trailing: { Keys(text: model.prefs.key.name) }) {
                Row(name: model.hasFinishedOne ? L("Zrobione. Pirx działa") : L("Czekam na Twoje pierwsze polecenie"), detail: model.hasFinishedOne ? L("Tego samego skrótu użyjesz w każdej aplikacji") : nil, isFirst: true) {
                    if model.hasFinishedOne { Pill(text: L("Działa"), tone: .good) } else {
                        Button(L("Wstaw przykład")) { model.tryIt(L("Otwórz Kalkulator i policz 17 procent z 340")) }.buttonStyle(.pirx)
                    }
                }
            }
            Card(L("Na co dzień")) {
                Row(name: L("Uruchamiaj Pirxa przy logowaniu"), detail: L("Skrót działa wtedy od razu po włączeniu Maca"), isFirst: true) {
                    Toggle(L("Uruchamiaj Pirxa przy logowaniu"), isOn: Binding { model.startsAtLogin } set: { model.setStartsAtLogin($0) }).toggleStyle(PirxSwitch())
                }
            }
            .task { model.askStartsAtLogin() }
            Card(L("Dobrze wiedzieć")) {
                Row(name: L("Zatrzymanie"), detail: L("Zatrzymuje w każdej chwili. Gdy Pirx pracuje w tle, naciśnij dwa razy"), isFirst: true) { Keys(text: "Esc") }
                Row(name: L("Dopowiedzenie"), detail: L("W trakcie pracy zmienia albo uzupełnia polecenie")) { Keys(text: model.prefs.key.name) }
                Row(name: L("Claude Code i Codex"), detail: L("Mogą zlecać Pirxowi pracę prosto ze swojej rozmowy")) {
                    Button(L("Podłącz")) { finish(); model.tab = .addOns }.buttonStyle(.pirxQuiet)
                }
            }
        }
    }
}
