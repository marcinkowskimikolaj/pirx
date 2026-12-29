import AppKit
import PirxCore
import PirxSession

/// Usuwa Pirxa i wszystko, co zostawia na Macu. Lista jest taka sama jak w docs/przewodniki/odinstalowanie.md.
struct Uninstall {
    var home = FileManager.default.homeDirectoryForCurrentUser
    var domains = ["pl.simplify.pirx", "pl.simplify.pirx.goscie"]
    var keychain: String? = "pl.simplify.pirx.sejf"
    /// Wpisy na listach zgód macOS.
    var permissions: String? = "pl.simplify.pirx"

    var folders: [URL] {
        ["Application Support/Pirx", "Caches/Pirx", "Caches/pl.simplify.pirx", "HTTPStorages/pl.simplify.pirx"].map { home.appendingPathComponent("Library/\($0)") }
    }

    /// Dane znikają dopiero, gdy Pirx się zamknie: inaczej zapisałby część z nich jeszcze raz.
    func cleaner(after pid: Int32) -> Process {
        let work = Process()
        work.executableURL = URL(fileURLWithPath: "/bin/zsh")
        let script = """
            pid=$1 keychain=$2 permissions=$3 count=$4; shift 4
            while kill -0 "$pid" 2>/dev/null; do sleep 0.2; done
            for domain in "${@[1,count]}"; do defaults delete "$domain"; rm -f -- ~/Library/Preferences/"$domain".plist; done
            for folder in "${@[count+1,-1]}"; do rm -rf -- "$folder"; done
            [[ -n $keychain ]] && security delete-generic-password -s "$keychain"
            [[ -n $permissions ]] && tccutil reset All "$permissions"
            exit 0
            """
        work.arguments = ["-fc", script, "pirx", "\(pid)", keychain ?? "", permissions ?? "", "\(domains.count)"] + domains + folders.map(\.path)
        (work.standardOutput, work.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice)
        return work
    }

    /// Pyta, a po „tak” odłącza AI, wyrzuca aplikację do Kosza i zamyka Pirxa. Zwraca, co stanęło na drodze.
    @MainActor static func ask(accounts: Int) async -> String? {
        let alert = NSAlert()
        alert.messageText = L("Usunąć Pirxa i jego dane?")
        alert.informativeText = (accounts == 0 ? "" : L("W Kontach są hasła: \(accounts). Przepadną na zawsze, więc najpierw skopiuj te, których potrzebujesz.") + "\n\n")
            + L("Znikną zapisane polecenia, historia, modele, ustawienia i zgody macOS. Claude Code, Codex i aplikacja Claude zostaną odłączone. Tego nie da się cofnąć.")
        alert.icon = Look.appIcon
        alert.alertStyle = .critical
        alert.addButton(withTitle: L("Nie usuwaj"))
        alert.addButton(withTitle: L("Usuń wszystko")).hasDestructiveAction = true
        guard alert.runModal() == .alertSecondButtonReturn else { return nil }
        // Kopia do prób ma własny folder, a ustawienia i pęk kluczy wspólne z prawdziwym Pirxem.
        guard ProcessInfo.processInfo.environment["PIRX_DANE"] == nil else { return L("To kopia do prób: niczego nie usuwam.") }
        await Task.detached {
            let agents = AgentInstaller(), me = Bundle.main.executablePath ?? ""
            for client in AgentClient.allCases where agents.state(of: client, executable: me) == .added { try? agents.remove(client) }
        }.value
        try? LoginItem.set(false)
        do {
            try FileManager.default.trashItem(at: Bundle.main.bundleURL, resultingItemURL: nil)
            try Uninstall().cleaner(after: ProcessInfo.processInfo.processIdentifier).run()
        } catch { return L("Nie udało się przenieść Pirxa do Kosza. Zrób to w Finderze, a potem usuń dane według instrukcji.") }
        NSApp.terminate(nil)
        return nil
    }
}
