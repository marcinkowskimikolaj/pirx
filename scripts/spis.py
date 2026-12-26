#!/usr/bin/env python3
"""Pisze docs/spis.md z kodu i sprawdza odnośniki w dokumentacji.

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
| codziennie o 8 *polecenie*, w dni robocze o 8:30 *polecenie* | rusza samo o tej porze |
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
| `mowa/` | modele mowy |

Ustawienia: `defaults read pl.simplify.pirx`. Klucz własnego modelu i konta: zaszyfrowany plik `sejf.pirx`, a klucz do niego w Pęku kluczy, pozycja `pl.simplify.pirx.sejf`.
"""
page = root / "docs/spis.md"
if "--sprawdz" not in sys.argv:
    page.write_text(text)
    print("zapisane: docs/spis.md")
problems = [] if page.exists() and page.read_text() == text else ["docs/spis.md jest nieaktualny: uruchom scripts/spis.py"]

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
