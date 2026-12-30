#!/usr/bin/env python3
"""Pisze docs/spis.md i docs/en/reference.md z kodu i sprawdza odnośniki w dokumentacji.

    scripts/spis.py            zapisz spis
    scripts/spis.py --sprawdz  nic nie zapisuj; błąd, gdy spis jest nieaktualny albo odnośnik prowadzi donikąd
"""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parents[1]
polish = (root / "swift/Sources/PirxCore/PolishWords.swift").read_text()
names = {
    "close tab": "zamyka kartę", "new tab": "otwiera kartę", "close window": "zamyka okno", "new window": "otwiera okno", "reload": "odświeża stronę",
    "go back": "wraca", "go forward": "idzie dalej", "scroll down": "przewija w dół", "scroll up": "przewija w górę", "scroll down by 1": "przewija trochę w dół",
    "scroll up by 1": "przewija trochę w górę", "scroll down by 2": "przewija o ekran w dół", "scroll up by 2": "przewija o ekran w górę", "again": "powtarza ostatni krok",
    "next tab": "następna karta", "previous tab": "poprzednia karta", "zoom in": "powiększa", "zoom out": "pomniejsza", "actual size": "zwykły rozmiar", "undo": "cofa",
    "redo": "ponawia", "copy": "kopiuje", "paste": "wkleja", "cut": "wycina", "select all": "zaznacza wszystko", "save": "zapisuje", "print": "drukuje",
}
table = polish.split("let forms: [(String, [String])] = [")[1].split("\n    ]\n")[0]
rows = [(command, re.findall(r'"([^"]+)"', said)) for command, said in re.findall(r'\("([^"]+)", \[([^\]]+)\]\)', table)]
missing = [command for command, _ in rows if command not in names]
if missing: sys.exit(f"Dopisz opis w scripts/spis.py: {', '.join(missing)}")

text = f"""# Spis poleceń i plików

[In English](en/reference.md)

<!-- Plik tworzy scripts/spis.py. Nie zmieniaj go ręcznie. -->

## Skróty

| Skrót | Co robi |
|---|---|
| ⌥ Spacja krótko | otwiera pole; w trakcie pracy: dopowiedzenie |
| ⌥ Spacja przytrzymana | słucha, dopóki trzymasz |
| ⇧⌥ Spacja | pyta o obrysowany fragment ekranu |
| Esc | zatrzymuje pracę albo zamyka odpowiedź |
| Esc dwa razy w ciągu sekundy | zatrzymuje pracę w tle |

Zamiast ⌥ Spacji możesz wybrać ⌃ Spację albo ⇧⌘ Spację: Konfiguracja › Start.

## Polecenia od ręki

Te działają od razu, bez pytania modelu. Wielkość liter i polskie znaki nie mają znaczenia; „proszę" i „teraz" można dodać.

| Powiedz albo wpisz | Co robi |
|---|---|
""" + "\n".join(f"| {', '.join(said)} | {names[command]} |" for command, said in rows) + """
| otwórz, uruchom albo odpal i nazwa aplikacji | otwiera ją |
| naciśnij i klawisze, np. „naciśnij cmd+t", „naciśnij strzałkę w dół" | naciska je |
| wpisz „tekst w cudzysłowie" | wpisuje go tam, gdzie jest kursor |

Dźwięk, okna, zrzut ekranu i notatki o Tobie: [Codzienne drobiazgi](przewodniki/codzienne-drobiazgi.md).

## Polecenia o poleceniach

| Powiedz albo wpisz | Co robi |
|---|---|
| osobno: *polecenie* | drugie zadanie obok bieżącego |
| zapisz to jako *nazwa* | nadaje nazwę poprzedniemu poleceniu |
| patrz, jak to robię | zapamiętuje to, co pokażesz, i powtarza |
| najpierw pokaż: *polecenie* | podaje plan i czeka na „tak” |
| pokaż numery | numeruje przyciski okna; potem wystarczy numer |
| gdy w *folder* pojawi się nowy PDF, *polecenie* | robi to przy każdym nowym pliku |
| codziennie o 8 *polecenie*, w dni robocze o 8:30 *polecenie*, w każdy poniedziałek o 9 *polecenie* | rusza samo o tej porze |
| co godzinę *polecenie*, co 30 minut *polecenie* | powtarza się, najczęściej co 15 minut |
| *nazwa* i to, co ma być w luce, np. „Faktura Nowak" | wykonuje zapisane polecenie z luką |
| za 10 minut *polecenie*, o 17:30 *polecenie*, jutro o 9 *polecenie* | rusza raz |
| przestań pilnować | kończy pilnowanie |

Po angielsku: separately: *polecenie*, save this as *nazwa*, every day at 8 *polecenie*, in 10 minutes *polecenie*, stop watching.

## Pliki

Wszystko w `~/Library/Application Support/Pirx/`:

| Plik | Co zawiera |
|---|---|
| `action-log.jsonl` | dziennik kroków |
| `przepisy.json` | zapamiętane drogi zapisanych poleceń |
| `mapy.json` | mapy poznanych miejsc |
| `wskazowki.json` | Twoje zasady dla miejsc i wskazówki, które Pirx zapisał po zadaniach |
| `sejf.pirx` | konta, hasła i klucz własnego modelu, zaszyfrowane |
| `glos.json` | programy do dyktowania dodane w zakładce Głos |
| `custom-words.txt` | słowa, które dyktowanie słyszy źle |
| `mowa/` | modele mowy |
| `models/` | model Pirxa, gdy go pobierzesz |

Ustawienia: `defaults read pl.simplify.pirx`. Klucz własnego modelu i konta: zaszyfrowany plik `sejf.pirx`, a klucz do niego w Pęku kluczy, pozycja `pl.simplify.pirx.sejf`. Jak usunąć wszystko: [Aktualizacja i odinstalowanie](przewodniki/odinstalowanie.md).
"""
english = {
    "close tab": "closes the tab", "new tab": "opens a tab", "close window": "closes the window", "new window": "opens a window", "reload": "reloads the page",
    "go back": "goes back", "go forward": "goes forward", "scroll down": "scrolls down", "scroll up": "scrolls up", "again": "repeats the last step", "next tab": "next tab",
    "previous tab": "previous tab", "zoom in": "zooms in", "zoom out": "zooms out", "actual size": "the usual size", "undo": "undoes", "redo": "redoes", "copy": "copies",
    "paste": "pastes", "cut": "cuts", "select all": "selects all", "save": "saves", "print": "prints",
}
text_en = """# Reference: requests and files

[Po polsku](../spis.md)

<!-- Written by scripts/spis.py. Do not change it by hand. -->

## Shortcuts

| Shortcut | What it does |
|---|---|
| ⌥ Space, a tap | opens the field; while Pirx works: add something |
| ⌥ Space, held | listens as long as you hold it |
| ⇧⌥ Space | asks about a part of the screen you draw around |
| Esc | stops the work or closes the answer |
| Esc twice within a second | stops work in the background |

Instead of ⌥ Space you can choose ⌃ Space or ⇧⌘ Space: Settings › Start.

## Instant requests

These work at once, without asking the model. Capital letters do not matter; "please" and "now" may be added.

| Say or type | What it does |
|---|---|
""" + "\n".join(f"| {command} | {english[command]} |" for command, _ in rows if command in english) + """
| open, launch or start and the name of an app | opens it |
| press and the keys, such as "press cmd+t" | presses them |
| type "text in quotes" | types it where the cursor is |

Sound, windows, screenshots and notes about you: [Everyday things](everyday.md).

## Requests about requests

| Say or type | What it does |
|---|---|
| separately: *request* | a second task beside the current one |
| save this as *name* | gives the last request a name |
| watch me do it | keeps what you show and repeats it |
| show me first: *request* | gives the plan and waits for "yes" |
| show numbers | numbers the buttons of the window; then the number is enough |
| when a new PDF appears in *folder*, *request* | does it for every new file |
| every day at 8 *request*, on workdays at 8:30 *request*, every Monday at 9 *request* | runs by itself at that time |
| every hour *request*, every 30 minutes *request* | repeats, at most every 15 minutes |
| in 10 minutes *request*, at 17:30 *request*, tomorrow at 9 *request* | runs once |
| *name* and what goes into the gap, such as "Invoice Nowak" | runs a saved request with a gap |
| stop watching | ends keeping watch |

## Files

All in `~/Library/Application Support/Pirx/`:

| File | What is in it |
|---|---|
| `action-log.jsonl` | the log of steps |
| `przepisy.json` | remembered ways of saved requests |
| `mapy.json` | maps of places Pirx has learned |
| `wskazowki.json` | your rules for places and hints Pirx noted after tasks |
| `sejf.pirx` | accounts, passwords and the key of your own model, encrypted |
| `glos.json` | dictation apps added under Voice |
| `custom-words.txt` | words that dictation hears wrong |
| `mowa/` | speech models |
| `models/` | Pirx's model, once you download it |

Settings: `defaults read pl.simplify.pirx`. The key to `sejf.pirx` is in the keychain, item `pl.simplify.pirx.sejf`. How to delete everything: [Updating and uninstalling](uninstall.md).
"""
problems = []
for name, wanted in (("docs/spis.md", text), ("docs/en/reference.md", text_en)):
    page = root / name
    if "--sprawdz" not in sys.argv:
        page.write_text(wanted)
        print("zapisane:", name)
    if not page.exists() or page.read_text() != wanted: problems.append(f"{name} jest nieaktualny: uruchom scripts/spis.py")

def anchors(path):
    return {re.sub(r"[^\w\- ]", "", line.lstrip("#").strip().lower()).replace(" ", "-") for line in path.read_text().splitlines() if line.startswith("#")}

pages = [*root.glob("*.md"), *(p for p in root.glob("docs/**/*.md"))]
for path in pages:
    for target in re.findall(r"\]\(([^)\s]+)\)|<img src=\"([^\"]+)\"|<a href=\"([^\"]+)\"", path.read_text()):
        target = next(filter(None, target))
        if re.match(r"[a-z]+:", target): continue
        file, _, anchor = target.partition("#")
        where = (path.parent / file).resolve() if file else path
        if not where.exists(): problems.append(f"{path.relative_to(root)}: nie ma {target}")
        elif anchor and where.suffix == ".md" and anchor not in anchors(where): problems.append(f"{path.relative_to(root)}: nie ma nagłówka #{anchor}")
print("\n".join(problems) or f"odnośniki w porządku ({len(pages)} stron)")
sys.exit(bool(problems))
