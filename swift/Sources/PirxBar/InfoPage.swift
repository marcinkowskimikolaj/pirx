import SwiftUI

/// Konfiguracja › O Pirxie: wersja, kod i do kogo napisać.
struct InfoPage: View {
    @ObservedObject var model: SettingsModel

    static let repository = URL(string: "https://github.com/\(Updater.repository)")!
    static let contact = "mikolaj@simplify.com.pl"

    var body: some View {
        PageTitle(title: "O Pirxie", fact: "Darmowy i otwarty. Możesz go używać, zmieniać i przekazywać dalej")
        UpdateCard()
        Card("Kod i pomoc") {
            link("square-terminal", "Repozytorium", "Kod, dokumentacja i lista zmian", "Otwórz", Self.repository, isFirst: true)
            link("circle-alert", "Zgłoś problem", "Napisz, co robiłeś i co się stało", "Zgłoś", Self.repository.appendingPathComponent("issues/new"))
            link("send", "Napisz do twórcy", Self.contact, "Napisz", URL(string: "mailto:\(Self.contact)?subject=Pirx%20\(Updater.shared.version)")!)
        }
        Card("Pierwsze uruchomienie", "Przeprowadza przez dostęp, model, głos i zgody. Twoje ustawienia zostają") {
            Row(name: "Przejdź je jeszcze raz", isFirst: true) { Button("Zacznij") { model.isSettingUp = true }.buttonStyle(.pirx) }
        }
        Card("Podziękowania", "Pirx wyrósł z projektu Skyfall, którego autorem jest Kamil Pyć. Licencja MIT") {
            link("external-link", "Biblioteki, modele i pomysły", "Lista użytych projektów z licencjami", "Pokaż", Self.repository.appendingPathComponent("blob/main/THIRD_PARTY_NOTICES.md"), isFirst: true)
        }
    }

    private func link(_ icon: String, _ name: String, _ detail: String, _ action: String, _ url: URL, isFirst: Bool = false) -> some View {
        Row(logo: .svg(icon), name: name, detail: detail, isFirst: isFirst) {
            Button(action) { NSWorkspace.shared.open(url) }.buttonStyle(.pirx).accessibilityLabel("\(action): \(name)")
        }
    }
}
