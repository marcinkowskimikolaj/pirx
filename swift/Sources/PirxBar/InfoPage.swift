import PirxCore
import PirxSession
import SwiftUI

/// Konfiguracja › O Pirxie: wersja, kod i do kogo napisać.
struct InfoPage: View {
    @ObservedObject var model: SettingsModel

    @AppStorage("pirx.language") private var language = ""
    private static let started = UserDefaults.standard.string(forKey: "pirx.language") ?? ""

    @State private var problem: String?

    static let repository = URL(string: "https://github.com/\(Updater.repository)")!
    static let contact = "mikolaj@simplify.com.pl"

    var body: some View {
        PageTitle(title: L("O Pirxie"), fact: L("Darmowy i otwarty. Możesz go używać, zmieniać i przekazywać dalej"))
        UpdateCard()
        Card(L("Język")) {
            Row(name: L("Język aplikacji"), detail: language == Self.started ? L("Polecenia możesz wydawać w dowolnym języku") : L("Zmieni się po ponownym uruchomieniu Pirxa"), isFirst: true) {
                if language != Self.started { Button(L("Uruchom ponownie")) { model.permissions.relaunch() }.buttonStyle(.pirx) }
                Segments(options: [("", L("Jak w macOS")), ("pl", "Polski"), ("en", "English")], selection: $language)
            }
        }
        Card(L("Kod i pomoc")) {
            link("square-terminal", L("Repozytorium"), L("Kod, dokumentacja i lista zmian"), L("Otwórz"), Self.repository, isFirst: true)
            link("circle-alert", L("Zgłoś problem"), L("Napisz, co robiłeś i co się stało"), L("Zgłoś"), Self.repository.appendingPathComponent("issues/new"))
            link("send", L("Napisz do twórcy"), Self.contact, L("Napisz"), URL(string: "mailto:\(Self.contact)?subject=Pirx%20\(Updater.shared.version)")!)
        }
        Card(L("Pierwsze uruchomienie"), L("Przeprowadza przez dostęp, model, głos i zgody. Twoje ustawienia zostają")) {
            Row(name: L("Przejdź je jeszcze raz"), isFirst: true) { Button(L("Zacznij")) { (model.setupStep, model.isSettingUp) = (.access, true) }.buttonStyle(.pirx) }
        }
        DemoCard(model: model)
        Card(L("Usuwanie"), L("Aplikacja, dane, hasła z Kont i zgody macOS")) {
            Row(name: L("Usuń Pirxa z tego Maca"), detail: problem ?? L("Najpierw pokaże, co przepadnie, i zapyta"), isFirst: true) {
                Button(L("Usuń…")) { Task { problem = await Uninstall.ask(accounts: Vault.shared.accounts.count) } }.buttonStyle(.pirx)
            }
        }
        Card(L("Podziękowania"), L("Pirx wyrósł z projektu Skyfall, którego autorem jest Kamil Pyć. Licencja MIT")) {
            link("external-link", L("Biblioteki, modele i pomysły"), L("Lista użytych projektów z licencjami"), L("Pokaż"), Self.repository.appendingPathComponent("blob/main/THIRD_PARTY_NOTICES.md"), isFirst: true)
        }
    }

    private func link(_ icon: String, _ name: String, _ detail: String, _ action: String, _ url: URL, isFirst: Bool = false) -> some View {
        Row(logo: .svg(icon), name: name, detail: detail, isFirst: isFirst) {
            Button(action) { NSWorkspace.shared.open(url) }.buttonStyle(.pirx).accessibilityLabel("\(action): \(name)")
        }
    }
}
