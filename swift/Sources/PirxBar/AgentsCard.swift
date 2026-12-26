import AppKit
import PirxCore
import SwiftUI

/// Połączenie z Claude Code, Codexem i aplikacją Claude: jedno kliknięcie, a potem zwykła rozmowa z nimi.
struct AgentsCard: View {
    @ObservedObject var model: SettingsModel
    @State private var busy: AgentClient?
    @State private var failed: AgentClient?
    @State private var isCopied = false

    private var executable: String { Bundle.main.executablePath ?? "" }
    private var shown: [AgentClient] { AgentClient.allCases.filter { model.agentStates[$0] != .missing } }

    var body: some View {
        Card(L("Claude Code i Codex"), L("Rozmawiasz z nimi jak zwykle, a gdy trzeba coś zrobić na Macu, klikają same przez Pirxa")) {
            VStack(spacing: 0) {
                Row(logo: .svg("send"), name: L("Niech Twoje AI podłączy się samo"), detail: L("Wklej skopiowany tekst do Claude Code, Codexa albo innego AI. Resztę zrobi samo"), isFirst: true) {
                    Button(isCopied ? L("Skopiowane") : L("Skopiuj dla AI")) { copyForAI() }.buttonStyle(.pirxMain)
                }
                ForEach(shown.isEmpty ? AgentClient.allCases : shown) { client in
                    Row(logo: .svg(client == .codex ? "logo-codex-color" : "logo-claude-color"), name: client.name, detail: detail(client)) { action(client) }
                }
                Row(name: L("Na ile im pozwalasz"), detail: rules) {
                    Segments(options: [(Prefs.Agents.off, L("Wyłączone")), (.look, L("Czytają")), (.act, L("Pytają")), (.alone, L("Działają same"))], selection: model.binding({ model.prefs.agents }, { model.prefs.agents = $0 }))
                }
            }
        }
        .task { await model.refreshAgents() }
    }

    private var rules: String {
        switch model.prefs.agents {
        case .off: model.prefs.hasChosenAgents ? L("Pirx nie odpowiada na ich prośby") : L("Zapyta, gdy któreś AI odezwie się pierwszy raz")
        case .look: L("Czytają okna, niczego nie zmieniają")
        case .act: L("Pytają o każdą aplikację i o ważne kroki")
        case .alone: L("Robią, o co prosisz, bez pytań. Potwierdzasz tylko płatność i zamknięcie konta")
        }
    }

    private func detail(_ client: AgentClient) -> String {
        if failed == client { return L("Nie udało się. Spróbuj jeszcze raz") }
        return switch model.agentStates[client] {
        case .added? where client == .claudeApp: L("Zamknij i otwórz aplikację Claude, a potem poproś: „ustaw mi Dock po lewej”")
        case .added?: L("Zacznij nową sesję i poproś: „ustaw mi Dock po lewej”")
        case .found?: L("Jedno kliknięcie, raz na zawsze")
        case .missing?: L("Nie ma go na tym Macu")
        case nil: L("Sprawdzam")
        }
    }

    @ViewBuilder private func action(_ client: AgentClient) -> some View {
        if busy == client { ProgressView().controlSize(.small) } else if model.agentStates[client] == .added {
            Button(L("Odłącz")) { change(client, connect: false) }.buttonStyle(.pirxQuiet).disabled(busy != nil).accessibilityLabel("\(L("Odłącz")): \(client.name)")
            Pill(text: L("Połączony"), tone: .good)
        } else if model.agentStates[client] == .found {
            Button(L("Połącz")) { change(client, connect: true) }.buttonStyle(.pirx).disabled(busy != nil).accessibilityLabel("\(L("Połącz")): \(client.name)")
        }
    }

    private func change(_ client: AgentClient, connect: Bool) {
        (busy, failed) = (client, nil)
        // Połączony, któremu nic nie wolno, wyglądałby na zepsuty.
        if connect, model.prefs.agents == .off { model.prefs.agents = .act }
        Task {
            let path = executable
            let isDone = await Task.detached { () -> Bool in
                (try? connect ? AgentInstaller().connect(client, executable: path) : AgentInstaller().remove(client)) != nil
            }.value
            await model.refreshAgents()
            (busy, failed) = (nil, isDone ? nil : client)
            model.changed()
        }
    }

    /// Instrukcja jest w aplikacji, więc działa bez internetu i zgadza się z tą wersją.
    static func messageForAI(guide: String) -> String {
        L("Podłącz się do Pirxa, programu, który klika na moim Macu. Instrukcja dla Ciebie jest w pliku \(guide). Przeczytaj ją, zrób wszystko, co trzeba, sprawdź połączenie i powiedz mi, co dalej.")
    }

    private func copyForAI() {
        let guide = Bundle.main.url(forResource: "dla-ai", withExtension: "md")?.path ?? InfoPage.repository.appendingPathComponent("blob/main/docs/dla-ai.md").absoluteString
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Self.messageForAI(guide: guide), forType: .string)
        if model.prefs.agents == .off { model.prefs.agents = .act; model.changed() }
        isCopied = true
        Task {
            try? await Task.sleep(for: .seconds(3))
            isCopied = false
        }
    }
}
