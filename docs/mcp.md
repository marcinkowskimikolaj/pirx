# Serwer MCP w Pirxie

[In English](en/mcp.md)

Pirx działa sam, z własnym polem na polecenia. Ma też w sobie serwer MCP. Podpinasz go do Claude Code, Codexa albo innego AI i Pirx klika prosto z Waszej rozmowy: Ty piszesz jak zwykle, a AI samo sięga po jego 25 narzędzi. MCP (Model Context Protocol) to wspólny sposób, w jaki programy AI używają innych programów.

![Claude Code, Codex, aplikacja Claude i inne klienty MCP łączą się z Pirxem, a Pirx pracuje w przeglądarce, Ustawieniach, programach Apple i reszcie aplikacji](obrazy/mcp-mapa.pl.png)

## Podłącz

Najprościej: Konfiguracja › **Dodatki** › **Skopiuj dla AI**, wklej do swojego AI. [Wszystkie sposoby krok po kroku](przewodniki/inni-agenci.md)

Claude Code i Codex w terminalu:

```sh
claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

Inny klient MCP. Większość przyjmuje taki zapis:

```json
{
  "mcpServers": {
    "pirx": {
      "command": "/Applications/Pirx.app/Contents/MacOS/Pirx",
      "args": ["--mcp"]
    }
  }
}
```

To serwer lokalny (stdio). Nie otwiera portu w sieci, nie potrzebuje klucza ani konta. Gdy Pirx nie działa, uruchomi się sam.

## Narzędzia

### Okna

| Narzędzie | Co robi | Tylko czyta |
|---|---|---|
| `look` | czyta okno jako tekst; każdy przycisk i pole ma swój numer, np. `[e12]` | tak |
| `open` | otwiera aplikację, adres, plik albo miejsce w Ustawieniach systemowych |  |
| `wait` | czeka, aż w oknie pojawi się albo zniknie podany tekst | tak |
| `screenshot` | robi zdjęcie okna, gdy nie ma w nim tekstu; wymaga zgody na obraz ekranu | tak |

### Klikanie i pisanie

| Narzędzie | Co robi | Tylko czyta |
|---|---|---|
| `steps` | robi kilka kroków jednym wywołaniem i raz mówi, co z nich wyszło; umie też otworzyć stronę i wybrać plik, więc to samo na wielu stronach mieści się w jednym wywołaniu |  |
| `click` | klika przycisk, pozycję menu albo punkt na obrazie |  |
| `type` | wpisuje tekst w pole |  |
| `set` | ustawia suwak, listę, przełącznik albo pole |  |
| `press` | naciska klawisz albo skrót |  |
| `select` | zaznacza podany tekst w polu |  |
| `move` | przeciąga jedną rzecz na drugą, np. plik do folderu |  |
| `scroll` | przewija; z `text` tak długo, aż ten tekst się pojawi |  |
| `draw` | rysuje linie z wciśniętym przyciskiem myszy, także w tle; bez `id` po obrazie okna |  |
| `script` | uruchamia AppleScript w jednej aplikacji, gdy zmian jest dużo |  |

### Konta

| Narzędzie | Co robi | Tylko czyta |
|---|---|---|
| `accounts` | pokazuje, do czego Pirx umie się zalogować; bez haseł | tak |
| `sign_in` | wpisuje login i hasło, ale tylko na stronie tego konta |  |
| `new_account` | zakłada konto i zachowuje wygenerowane hasło w sejfie |  |
| `confirm` | wpisuje kod z aplikacji albo z maila, otwiera link potwierdzający |  |
| `mail` | czyta skrzynkę agenta z ostatnich 7 dni; kody są wycięte | tak |

### Pomoc

| Narzędzie | Co robi | Tylko czyta |
|---|---|---|
| `files` | znajduje pliki po nazwie | tak |
| `choose_file` | wskazuje plik w oknie wyboru albo zapisuje pod podaną nazwą, także w tle |  |
| `saved` | robi [zapisane polecenie](przewodniki/zapisane-polecenia.md) człowieka znaną drogą, np. „Faktura Nowak”; bez nazwy podaje listę |  |
| `show` | zaznacza miejsce na ekranie i podpisuje je; niczego nie zmienia | tak |
| `hand_over` | oddaje Ci krok, który możesz zrobić tylko Ty | tak |
| `done` | kończy pracę, pokazuje wynik i zamyka strony, które sesja otworzyła. `keep_open` je zostawia, a `save_as` zapisuje pracę jako [polecenie](przewodniki/zapisane-polecenia.md) | tak |

## Jedno zadanie od środka

```json
{ "name": "open", "arguments": { "app": "Calculator" } }
{ "name": "steps", "arguments": { "steps": [
  { "do": "click", "name": "3" }, { "do": "click", "name": "4" }, { "do": "click", "name": "0" }
] } }
{ "name": "done", "arguments": { "text": "Calculator shows 340." } }
```

`look` i `open` zwracają okno jako tekst, więc AI nie zgaduje miejsca ze zdjęcia. Po każdym kroku dostaje informację, co się zmieniło.

## Dobre na początek

- „Przełącz Maca na ciemny wygląd i ustaw Dock po lewej”.
- „Otwórz w Safari stronę, którą właśnie zbudowaliśmy, przejdź formularz i popraw w kodzie to, co nie działa”.
- „Posprzątaj folder Pobrane: zdjęcia osobno, PDF-y osobno”.
- „Przepisz tabelę z tej rozmowy do Numbers”.

## Granice

- Przy pierwszej prośbie Pirx pyta, czy to AI może pracować na Twoim Macu. Potem wybierasz: **Czytają**, **Pytają** albo **Działają same**.
- Płatność i zamknięcie konta zawsze czekają na Twoje kliknięcie.
- Hasła wpisuje Pirx. AI ich nie widzi.
- Test „nie jestem robotem” robi człowiek. AI dostaje informację, żeby go o to poprosić.
- Terminal i menedżery haseł są niedostępne.
- Naraz mogą pracować dwie sesje.
- To zabezpieczenie przed pomyłką, nie piaskownica. [Zgody i granice](pojecia/zgody.md)

Dla AI: [instrukcja podłączenia](dla-ai.md). Dla rozwijających: [nowe narzędzie](rozwoj/nowe-narzedzie.md).
