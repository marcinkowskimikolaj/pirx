import Foundation

// ---------------------------------------------------------------------------
// SettingsPane — what may be changed in System Settings, by its pane
//
// Setting up the Mac is what sessions of Claude Code need most, and also where
// a program could give itself rights. So the pane decides: how things look and
// feel goes once the app is allowed, who may do what is the person's alone,
// and everything else waits for a click, change by change.
// ---------------------------------------------------------------------------

public enum SettingsPane: Equatable, Sendable {
    case free, asks, personOnly

    /// By the section marked in the sidebar, the same in every language ("com.apple.settings.trackpad"), and the title
    /// of the window for the pages under General. What is on no list is the person's: macOS renames its panes.
    public init(section: String?, title: String) {
        let section = section.map { $0.components(separatedBy: ".").last ?? "" }, title = foldedWords(title).joined(separator: " ")
        switch section {
        case "general"?, nil:
            // Without a marked section the page can also be one of Privacy, and those have names like "Focus", "Bluetooth".
            self = Self.harmlessPages.contains(title) ? .free : Self.otherPages.contains(title) && section != nil ? .asks : .personOnly
        case let section?:
            self = Self.harmless.contains(section) ? .free : Self.other.contains(section) ? .asks : .personOnly
        }
    }

    /// How the Mac looks, sounds and feels. Seen at once, and changed back as easily.
    private static let harmless: Set = [
        "appearance", "controlCenter", "desktopAndDock", "displayAndBrightness", "focus", "keyboard", "mouse", "notifications", "search", "sounds", "trackpad", "wallpaper",
    ]
    private static let other: Set = ["accessibility", "battery", "energy", "bluetooth", "gameCenter", "network", "printerAndScanner", "screenTime", "siri", "wifi"]
    private static let harmlessPages: Set = [
        "ogolne", "general", "jezyk i region", "language region", "data i czas", "date time", "wyglad", "appearance", "biurko i dock", "desktop dock", "klawiatura", "keyboard",
        "gladzik", "trackpad", "mysz", "mouse", "dzwiek", "sound", "tapeta", "wallpaper", "wyswietlacze", "displays", "powiadomienia", "notifications", "pasek menu", "menu bar", "spotlight",
    ]
    private static let otherPages: Set = [
        "uaktualnienia", "software update", "pamiec", "storage", "time machine", "logowanie", "login items", "rzeczy i rozszerzenia otwierane podczas logowania", "login items extensions",
        "airdrop i continuity", "airdrop continuity", "informacje", "about",
    ]
}

public func isSystemSettings(name: String?, bundleId: String?) -> Bool {
    bundleId?.lowercased() == "com.apple.systempreferences" || ["system settings", "ustawienia systemowe"].contains(name?.lowercased() ?? "")
}

/// Whether a step can change something there. Going through panes, reading and searching cannot.
public func changesSettings(_ action: PlannedAction) -> Bool {
    switch action {
    case .click(let element, _, _):
        // "View" lists the panes.
        if let menu = element.menu { return !["widok", "view"].contains(menu.first?.lowercased() ?? "") }
        return !["AXRow", "AXCell", "AXOutline", "AXStaticText", "AXImage", "AXLink", "AXHeading", "AXScrollArea", "AXSearchField"].contains(element.role)
            && !(fieldRoles.contains(element.role) && field(of: element).isSearch) && !isWayBack(element.label)
    case .type(_, let into): return into.map { !field(of: $0).isSearch } ?? true
    case .press(let combo): return !(combo.key == "escape" || ["cmd+f", "cmd+[", "cmd+]"].contains(combo.keys))
    case .clickPoint, .drag: return true
    case .scroll, .open, .openURL, .point, .highlight, .answer, .decline, .ask: return false
    }
}

/// Buttons that only go back or close. "Next" is none: it can be the next step of an assistant.
private func isWayBack(_ label: String) -> Bool {
    ["wstecz", "wroc", "back", "anuluj", "cancel", "zamknij", "close", "pokaz szczegoly", "show detail", "show details"].contains(foldedWords(label).joined(separator: " "))
}
