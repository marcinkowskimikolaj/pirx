# Pirx dla Claude Code i Codex

[In English](../en/claude-code-codex.md)

Pracujesz w terminalu z Claude Code albo Codexem i trzeba coś ustawić na Macu: Dock, gładzik, preferencje programu, formularz na stronie. Sesja robi to sama przez Pirxa, w tle, a Ty zostajesz w terminalu.

![Claude Code przełącza Maca na ciemny wygląd przez Pirxa](../obrazy/claude-code.gif)

## Podłącz raz

1. Konfiguracja › **Dodatki** › Claude Code i Codex: wybierz, jak samodzielnie mają pracować:

   | Tryb | Co to znaczy |
   |---|---|
   | **Wyłączone** | żadna sesja nie używa Pirxa |
   | **Czytają** | sesja widzi okna, ale niczego nie dotyka |
   | **Pytają** | klikasz zgodę na nową aplikację oraz na wysłanie, usunięcie i zakup |
   | **Działają same** | robią, o co prosisz w terminalu, bez pytań; klikasz tylko zgodę na płatność i zamknięcie konta |

2. Po wyborze pod spodem pojawią się programy: Claude Code, Codex i aplikacja Claude na Maca. Kliknij **Podłącz** przy tych, których używasz. Aplikację Claude otwórz potem od nowa.
3. Zacznij nową sesję i poproś zwyczajnie:

   > Ustaw mi Dock po lewej i wyłącz animację otwierania aplikacji.

Wolisz w terminalu? To samo robi `claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp` albo `codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp`. Inny program z obsługą MCP dodaj tym samym poleceniem.

## Jak to wygląda

- Sesja sama czyta okno i sama decyduje o krokach. Nie ma pośrednika, więc nic z rozmowy się nie gubi, a każdy krok wraca do niej z informacją, co się zmieniło.
- W rogu ekranu widzisz pasek z nazwą sesji i tym, co robi. Główny Pirx (⌥ Spacja) jest w tym czasie wolny. Naraz mogą pracować dwie sesje.
- **Dopowiedz** w pasku dopisuje coś do pracy. Sesja dostanie to z następną odpowiedzią.
- **Zatrzymaj** albo Esc dwa razy kończy. Sesja ma wtedy zapytać Cię w terminalu, co dalej.
- Gdy Pirx nie działa, uruchomi się sam. Po 10 minutach ciszy praca się kończy, a następne polecenie zaczyna ją od nowa.

## O co pyta w trybie „Pytają”

| Co | Jak |
|---|---|
| Pierwszy raz w danej aplikacji | klikasz „Zawsze" albo „Tylko teraz". Te zgody są osobne od Twoich własnych |
| Wysłanie, usunięcie, zakup | zawsze Twoje kliknięcie |
| Ustawienia: wygląd, Dock, klawiatura, gładzik, mysz, dźwięk, tapeta, ekrany, powiadomienia, skupienie | bez pytania o każdą zmianę |
| Ustawienia: Wi-Fi, Bluetooth, sieć, bateria, Siri, dostępność, logowanie, uaktualnienia | każda zmiana za kliknięciem |
| Ustawienia: prywatność, hasła, Touch ID, konta, udostępnianie i wszystko, czego Pirx nie zna | zmieniasz tylko Ty. Sesja otwiera właściwe miejsce i czeka |
| Terminal, menedżery haseł | nigdy |

Zgody możesz poprawić, przenosząc przełącznik na **Czytają**: sesja widzi wtedy okna, ale niczego nie dotyka.

## Mniej pytań w samym terminalu

Claude Code i Codex mają też własne pytania o zgodę na narzędzia, niezależne od Pirxa. Skoro o ważne kroki pyta Pirx, możesz je wyłączyć tylko dla niego:

- **Claude Code**: przy pierwszym pytaniu wybierz, żeby więcej nie pytał, albo dopisz `mcp__pirx` do `permissions.allow` w `~/.claude/settings.json`.
- **Codex**: w `~/.codex/config.toml`, w części `[mcp_servers.pirx]`, dopisz `default_tools_approval_mode = "approve"`. W `codex exec` bez tego kliknięcia są odrzucane, bo nie ma kogo zapytać.

## Gdy coś nie działa

- **Sesja nie widzi Pirxa.** Narzędzia wczytują się na początku sesji: zacznij nową. W Claude Code sprawdzisz to przez `/mcp`.
- **„Pirx is not running, or coding agents are turned off".** Przełącznik w Dodatkach jest na „Wyłączone".
- **Krok „nadal czeka".** W pasku Pirxa jest pytanie. Codex przerywa wywołanie po minucie, dlatego po 50 sekundach sesja dostaje taką odpowiedź i odbiera wynik osobno. Nic nie ginie.

Narzędzia: `look`, `open`, `steps`, `click`, `set`, `type`, `press`, `select`, `move`, `scroll`, `script`, `files`, `screenshot`, `show`, `draw`, `accounts`, `sign_in`, `new_account`, `confirm`, `mail`, `wait`, `hand_over`, `done`. Połączenie działa tylko na tym Macu i tylko dla Twojego konta.
