import PirxSession
import SwiftUI

/// Konfiguracja › Konta: skrzynka agenta i konta, na które może się logować.
struct AccountsPage: View {
    @ObservedObject var model: SettingsModel
    @State private var accounts: [VaultAccount] = []
    @State private var draft: Draft?
    @State private var mailbox: Mailbox?
    @State private var address = ""
    @State private var server = ""
    @State private var mailPassword = ""
    @State private var mailState = SettingsModel.Check.idle
    @State private var isAddingMail = false
    @State private var problem = ""
    @State private var moved = ""
    @State private var isInBrowser = true
    @State private var copied: String?

    /// Wpis w trakcie pisania. Hasła z Pęku kluczy tu nie ma: puste pole zostawia dotychczasowe.
    struct Draft { var account: VaultAccount, password = "", seed = "", isNew: Bool }

    var body: some View {
        PageTitle(title: "Konta", fact: "Pirx ma własny, zaszyfrowany pęk kluczy na tym Macu. Hasła wpisuje sam, a model nigdy ich nie widzi")
        Card(title: "Skrzynka agenta", detail: mailbox == nil ? "Na nią przychodzą kody i linki, gdy agent zakłada konto. Najlepiej osobna, nie Twoja prywatna" : mailbox?.address, trailing: {
            if mailbox != nil {
                Button("Sprawdź") { check() }.buttonStyle(.pirx).disabled(mailState == .running)
                Button("Odłącz") { Vault.deleteMail(); (mailbox, mailState) = (nil, .idle) }.buttonStyle(.pirx)
            } else if !isAddingMail {
                Button { isAddingMail = true } label: { ButtonText(text: "Podłącz", icon: "plus") }.buttonStyle(.pirx)
            }
        }) {
            if mailbox == nil, isAddingMail {
                VStack(alignment: .leading, spacing: 12) {
                    Segments(options: [(true, "Gmail w przeglądarce"), (false, "Inna, przez IMAP")], selection: $isInBrowser)
                    Text(isInBrowser ? "Zaloguj się na tę skrzynkę w przeglądarce. Pirx otworzy ją w tle, znajdzie kod, wpisze go i zamknie kartę. Hasła tu nie potrzeba."
                        : "Pirx czyta pocztę wprost z serwera. Gmail, iCloud i Yahoo wymagają do tego hasła aplikacji, które tworzysz w ustawieniach konta.")
                        .font(Look.sans(12)).foregroundStyle(Look.muted).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Field(label: "Adres", prompt: "agent@gmail.com", text: $address, showsLabel: true)
                        if !isInBrowser { Field(label: "Hasło aplikacji", prompt: "Hasło aplikacji", text: $mailPassword, showsLabel: true, isSecret: true) }
                    }
                    if !isInBrowser { Field(label: "Serwer", prompt: Mailbox.server(for: address).isEmpty ? "Serwer IMAP" : Mailbox.server(for: address), text: $server, showsLabel: true) }
                    HStack(spacing: 8) {
                        Spacer()
                        Button("Anuluj") { clearMail() }.buttonStyle(.pirx)
                        Button("Podłącz") { connect() }.buttonStyle(.pirxMain).disabled(!address.contains("@") || !isInBrowser && mailPassword.isEmpty)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 12)
            }
            switch mailState {
            case .idle: EmptyView()
            case .running: note("Łączę się ze skrzynką", Look.muted)
            case .works(let text): note(text, Look.muted)
            case .failed(let text): note(text, Look.orange)
            }
        }
        Card(title: "Konta", detail: "Przełącznik mówi, czy agent może się na nie logować", trailing: {
            if draft == nil, !accounts.isEmpty {
                Button { draft = Draft(account: VaultAccount(name: "", host: "", user: Vault.mailbox?.address ?? ""), isNew: true) } label: { ButtonText(text: "Dodaj", icon: "plus") }.buttonStyle(.pirx)
            }
        }) {
            if !moved.isEmpty { note(moved, Look.muted) }
            if draft?.isNew == true { editor }
            if accounts.isEmpty, draft == nil {
                EmptyState(icon: "key-round", title: "Nie ma jeszcze kont", text: "Dodaj konto, na które Pirx ma się logować, albo poproś agenta, żeby założył nowe.") {
                    Button("Dodaj konto") { draft = Draft(account: VaultAccount(name: "", host: "", user: Vault.mailbox?.address ?? ""), isNew: true) }.buttonStyle(.pirx)
                }
            }
            ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                if draft?.account.id == account.id { editor } else { row(account, isFirst: index == 0) }
            }
        }
        .onAppear { (accounts, mailbox) = (Vault.shared.accounts, Vault.mailbox) }
    }

    private func note(_ text: String, _ color: Color) -> some View {
        Text(text).font(Look.sans(12)).foregroundStyle(color).padding(.horizontal, 20).padding(.bottom, 12).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ account: VaultAccount, isFirst: Bool) -> some View {
        Row(name: account.name, detail: "\(account.host), \(account.user)" + (account.isByAgent ? ", założone przez agenta" : "") + (account.hasCodes ? ", z kodami" : ""), isFirst: isFirst) {
            Button(copied == account.id ? "Skopiowane" : "Kopiuj hasło") { copy(account) }.buttonStyle(.pirx)
            Button("Zmień") { draft = Draft(account: account, isNew: false) }.buttonStyle(.pirx)
            Toggle("Agent może używać: \(account.name)", isOn: Binding { account.isUsable } set: { on in
                var changed = account
                changed.isUsable = on
                Vault.shared.save(changed)
                accounts = Vault.shared.accounts
            }).toggleStyle(PirxSwitch()).help("Agent może używać")
        }
    }

    @ViewBuilder private var editor: some View {
        if let draft {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Field(label: "Nazwa", prompt: "Nazwa", text: bind(\.account.name), showsLabel: true)
                    Field(label: "Strona", prompt: "github.com", text: bind(\.account.host), showsLabel: true)
                }
                HStack(spacing: 8) {
                    Field(label: "Login", prompt: "Login albo e-mail", text: bind(\.account.user), showsLabel: true)
                    Field(label: "Hasło", prompt: draft.isNew ? "Hasło" : "Bez zmian", text: bind(\.password), showsLabel: true, isSecret: true)
                }
                Field(label: "Klucz kodów", prompt: draft.account.hasCodes ? "Klucz kodów z aplikacji: bez zmian" : "Klucz kodów z aplikacji, jeśli strona ich wymaga", text: bind(\.seed), showsLabel: true, isSecret: true)
                HStack(spacing: 8) {
                    if !draft.isNew {
                        Button("Usuń") { Vault.shared.delete(draft.account); finish() }.buttonStyle(.pirx).accessibilityLabel("Usuń konto z Pirxa")
                        Button("Przenieś do Pęku kluczy Apple") {
                            guard Vault.shared.moveToApple(draft.account) else { return problem = "Pęk kluczy Apple nie przyjął hasła" }
                            moved = draft.account.hasCodes ? "Hasło jest w Pęku kluczy Apple. Konto zostaje też tutaj, bo ma kody 2FA" : "Przeniesione. Znajdziesz je w aplikacji Dostęp do pęku kluczy pod nazwą \(draft.account.host)"
                            finish()
                        }.buttonStyle(.pirx)
                    }
                    if !problem.isEmpty { Text(problem).font(Look.sans(12)).foregroundStyle(Color(hex: 0xB42318)).fixedSize(horizontal: false, vertical: true) }
                    Spacer()
                    Button("Anuluj") { problem = ""; finish() }.buttonStyle(.pirx)
                    Button("Zapisz") { save(draft) }.buttonStyle(.pirxMain).disabled(!isComplete(draft))
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
    }

    private func bind(_ path: WritableKeyPath<Draft, String>) -> Binding<String> { Binding { draft?[keyPath: path] ?? "" } set: { draft?[keyPath: path] = $0 } }

    private func isComplete(_ draft: Draft) -> Bool {
        Vault.plainHost(draft.account.host).contains(".") && !draft.account.user.isEmpty && (!draft.isNew || !draft.password.isEmpty) && (draft.seed.isEmpty || TOTP.code(seed: draft.seed) != nil)
    }

    private func save(_ draft: Draft) {
        var account = draft.account
        account.host = Vault.plainHost(account.host)
        if account.name.trimmingCharacters(in: .whitespaces).isEmpty { account.name = account.host }
        guard Vault.shared.save(account, password: draft.password, seed: draft.seed) else { return problem = "Nie udało się zapisać. Sprawdź, czy na dysku jest miejsce, i zapisz jeszcze raz" }
        problem = ""
        finish()
    }

    private func finish() { (draft, accounts) = (nil, Vault.shared.accounts) }

    /// Schowek zapomina hasło po minucie, a menedżery schowka go nie zapisują.
    private func copy(_ account: VaultAccount) {
        guard let password = Vault.shared.password(of: account) else { return }
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(password, forType: .string)
        board.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        let count = board.changeCount
        copied = account.id
        Task {
            try? await Task.sleep(for: .seconds(3))
            copied = nil
            try? await Task.sleep(for: .seconds(57))
            if board.changeCount == count { board.clearContents() }
        }
    }

    private func connect() {
        var new = Mailbox(address: address, server: isInBrowser ? "" : server)
        new.isInBrowser = isInBrowser
        Vault.saveMail(new, password: isInBrowser ? "" : mailPassword)
        mailState = .running
        Task {
            if let problem = await Vault.checkMail() {
                Vault.deleteMail()
                mailState = .failed(problem)
            } else {
                clearMail()
                (mailbox, mailState) = (Vault.mailbox, .works(Vault.mailbox?.isInBrowser == true ? "Podłączona. Zostaw ją zalogowaną w przeglądarce" : "Skrzynka działa"))
            }
        }
    }

    private func check() {
        mailState = .running
        Task { mailState = await Vault.checkMail().map { .failed($0) } ?? .works("Skrzynka działa") }
    }

    private func clearMail() { (address, server, mailPassword, isAddingMail, mailState) = ("", "", "", false, .idle) }
}
