# Pirx dla Claude Code i Codexa

[In English](../en/claude-code-codex.md)

Rozmawiasz z Claude Code, Codexem albo aplikacją Claude i trzeba coś zrobić na Macu: zmienić ustawienie, wypełnić formularz, zajrzeć do aplikacji. AI klika wtedy za Ciebie przez Pirxa, w tle. Ty dalej piszesz w swoim oknie.

![Rozmawiasz z Claude lub Codexem, AI prosi Pirxa, Pirx klika w tle, AI widzi wynik i rozmawia dalej](../obrazy/mcp.pl.png)

Łączy je MCP, czyli wspólny sposób, w jaki programy AI używają innych programów. Wystarczy podłączyć raz.

## Sposób 1: AI podłącza się samo

Dla Claude Code i Codexa.

1. Konfiguracja › **Dodatki** › Claude Code i Codex › **Skopiuj dla AI**.
2. Wklej skopiowany tekst do rozmowy. AI przeczyta instrukcję, uruchomi jedno polecenie i sprawdzi połączenie. Może przy tym zapytać o zgodę na odczyt pliku i to polecenie.
3. Zacznij **nową** sesję i poproś:

   > Ustaw mi Dock po lewej.

![Karta Claude Code i Codex w Dodatkach: Skopiuj dla AI, Połącz przy każdym programie i wybór, na ile im pozwalasz](../obrazy/polacz-ai.png)

Instrukcja jest w aplikacji, więc zgadza się z Twoją wersją Pirxa. Tę samą znajdziesz tu: [instrukcja dla AI](../dla-ai.md). Jeśli kopiujesz jej adres z internetu zamiast używać przycisku, Pirx zapyta przy pierwszej prośbie Twojego AI. Kliknij **Pozwól**.

## Sposób 2: przycisk Połącz

1. Konfiguracja › **Dodatki** › Claude Code i Codex. Widzisz programy, które Pirx znalazł na tym Macu.
2. Kliknij **Połącz** przy Claude Code, Codexie albo **Claude, aplikacja na Maca**. Pojawi się znaczek **Połączony**.
3. Zacznij nową sesję. Aplikację Claude zamknij i otwórz od nowa.

Ta sama karta jest w ostatnim kroku pierwszego uruchomienia. W zakładce **Start** prowadzi do niej wiersz **Claude Code i Codex**. **Odłącz** cofa połączenie.

## Sposób 3: polecenie w terminalu

Claude Code:

```sh
claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

Codex:

```sh
codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

Inny program z obsługą MCP: dodaj lokalny serwer z poleceniem `/Applications/Pirx.app/Contents/MacOS/Pirx` i argumentem `--mcp`.

Przy pierwszej prośbie Twojego AI Pirx zapyta, czy może ono pracować na Twoim Macu. Kliknij **Pozwól**. Potem możesz zmienić, [na ile pozwalasz](#na-ile-im-pozwalasz).

## O co możesz poprosić

Tak wygląda praca w terminalu. Piszesz zwykłe zdania, a AI samo wywołuje Pirxa:

```text
> Policz w Kalkulatorze na moim Macu 17 procent z 340
  pirx: open Kalkulator, steps, done
  Kalkulator pokazuje 57,8.

> A teraz dodaj tam do tego 100
  pirx: steps, look, steps, done
  Po dodaniu 100 Kalkulator pokazuje 157,8.
```

![Claude Code przełącza Maca na ciemny wygląd przez Pirxa](../obrazy/claude-code.gif)

- „Ustaw mi Dock po lewej i wyłącz animację otwierania aplikacji”.
- „Wyłącz dźwięk powiadomień ze Slacka”.
- „Otwórz stronę, którą właśnie poprawiamy, wypełnij formularz i powiedz, co nie działa”.
- „Wpisz zadania z tej rozmowy do Przypomnień”.
- „Znajdź w Mailu numer zamówienia i wstaw go do arkusza w Numbers”.
- „Zaloguj się do panelu hostingu i sprawdź, kiedy wygasa domena”. Konto dodaj wcześniej w [Kontach](konta.md).
- „Zrób zrzut okna mojej aplikacji i porównaj go z projektem”. Do zrzutów Pirx potrzebuje zgody na [obraz ekranu](fragment-ekranu.md#zgoda-na-obraz-ekranu).
- „Otwórz miejsce, w którym daje się programom dostęp do mikrofonu, i powiedz, co mam włączyć”.

## Na ile im pozwalasz

Wybierasz to w wierszu **Na ile im pozwalasz**, pod listą programów.

| Tryb | Co to znaczy |
|---|---|
| **Wyłączone** | Pirx nie odpowiada na ich prośby |
| **Czytają** | czytają okna, niczego nie zmieniają |
| **Pytają** | klikasz zgodę na każdą nową aplikację i na ważne kroki |
| **Działają same** | robią, o co prosisz, bez pytań; klikasz tylko zgodę na płatność i zamknięcie konta |

**Skopiuj dla AI**, **Połącz** i zgoda przy pierwszej prośbie zmieniają **Wyłączone** na **Pytają**. Innego wyboru nie ruszają. Zmiana trybu działa od razu i kończy pracę, która właśnie trwa.

## O co pyta w trybie „Pytają”

| Co | Jak |
|---|---|
| Pierwszy raz w danej aplikacji | klikasz **Zawsze** albo **Tylko teraz** |
| Wysłanie, usunięcie i inne kroki nie do cofnięcia | klikasz zgodę; ten sam przycisk w tej samej aplikacji nie pyta drugi raz, dopóki trwa ta praca |
| Płatność, zamknięcie konta | klikasz za każdym razem |
| Logowanie, nowe konto albo kod z [sejfu](konta.md) | klikasz za każdym razem |
| Ustawienia: wygląd, Dock, klawiatura, gładzik, mysz, dźwięk, tapeta, ekrany, powiadomienia, skupienie | bez pytania o każdą zmianę |
| Ustawienia: Wi-Fi, Bluetooth, sieć, bateria, Siri, dostępność, logowanie, uaktualnienia | klikasz zgodę na zmianę |

Dwie rzeczy są takie same także w trybie **Działają same**:

- Prywatność, hasła, Touch ID, konta i udostępnianie w Ustawieniach systemowych zmieniasz tylko Ty. Sesja otwiera właściwe miejsce i czeka.
- Terminal i menedżery haseł są niedostępne.

Zgody dane przez **Zawsze** są osobne od Twoich własnych. Cofniesz je w Konfiguracji › **Zgody** › Ze zgodą na stałe dla sesji z terminala. Aplikacje z części **Zablokowane** są zamknięte także dla sesji.

## Jak to wygląda

- Sesja sama czyta okno i sama decyduje o krokach. Drugiego modelu po drodze nie ma. Po każdym kroku dostaje informację, co się zmieniło.
- W rogu ekranu widzisz pasek z nazwą sesji i tym, co robi. Główny Pirx (⌥ Spacja) jest w tym czasie wolny.
- Strony sesja otwiera w jednym własnym oknie przeglądarki i zamyka je po skończeniu. Twoich kart i okien nie rusza. Gdy chcesz stronę zatrzymać, powiedz jej: „zostaw to otwarte”.
- Naraz mogą pracować dwie sesje. Do tej liczby wlicza się też zadanie zlecone przez [„osobno”](kilka-zadan.md).
- **Dopowiedz** w pasku dopisuje coś do pracy. Sesja dostanie to z następną odpowiedzią.
- **Zatrzymaj** albo Esc dwa razy kończy pracę. Sesja ma wtedy zapytać Cię, co dalej.
- Gdy Pirx nie działa, uruchomi się sam. Po 10 minutach ciszy praca się kończy, a następna prośba zaczyna ją od nowa.

## Zobacz, co zrobiły

![Praca Claude Code z rozwiniętymi krokami: otwarcie strony, wpisywanie w pola, kliknięcia, plik i wysłanie za zgodą](../obrazy/historia.png)

Konfiguracja › **Start** › Ostatnio zrobione pokazuje też pracę sesji. Strzałka rozwija kroki z godziną. Przy polach widać nazwę, nigdy to, co zostało wpisane. Jak długo Pirx to pamięta, ustawisz w **Zgody › Historia poleceń**.

## Mniej pytań w samym terminalu

Claude Code i Codex mają też własne pytania o zgodę na narzędzia, niezależne od Pirxa. Skoro o ważne kroki pyta Pirx, możesz je wyłączyć tylko dla niego:

- **Claude Code**: przy pierwszym pytaniu wybierz, żeby więcej nie pytał, albo dopisz `mcp__pirx` do `permissions.allow` w `~/.claude/settings.json`.
- **Codex**: w `~/.codex/config.toml`, w części `[mcp_servers.pirx]`, dopisz `default_tools_approval_mode = "approve"`. W `codex exec` bez tego kliknięcia są odrzucane, bo nie ma kogo zapytać.

## Gdy coś nie działa

- **Sesja nie widzi Pirxa.** Narzędzia wczytują się na początku sesji: zacznij nową. W Claude Code sprawdzisz to przez `/mcp`.
- **„Pirx is not running, or coding agents are turned off”.** W wierszu **Na ile im pozwalasz** jest **Wyłączone**. Wybierz inny tryb.
- **Programu nie ma na liście albo jest przy nim „Nie ma go na tym Macu”.** Pirx szuka poleceń `claude` i `codex` w typowych folderach. Jeśli masz je gdzie indziej, użyj sposobu 1 albo 3.
- **Po połączeniu przez terminal nadal widać „Połącz”.** Pirx jest w innym folderze niż ten z polecenia. Kliknij **Połącz**, a Pirx wpisze właściwy.
- **Krok „still waits”.** W pasku Pirxa jest pytanie do Ciebie. Codex przerywa wywołanie po minucie, dlatego po 50 sekundach sesja dostaje taką odpowiedź i odbiera wynik osobno. Nic nie ginie.
- **„Two other tasks work beside Pirx already”.** Pracują już dwie sesje albo zadania. Zakończ jedno z nich.

Narzędzia: `look`, `open`, `steps`, `click`, `set`, `type`, `press`, `select`, `move`, `scroll`, `script`, `files`, `choose_file`, `screenshot`, `show`, `draw`, `accounts`, `sign_in`, `new_account`, `confirm`, `mail`, `wait`, `hand_over`, `done`. Połączenie działa tylko na tym Macu i tylko dla Twojego konta.
