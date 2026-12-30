# Budowanie i testy

[In English](../en/development/building.md)

**Wymagania:** Apple silicon i Xcode 27. Gotowa aplikacja działa od macOS 15. Gdy masz kilka wersji Xcode, wskaż właściwą:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

## Zbuduj i uruchom

```sh
cd swift
swift build --product PirxBar          # ok. 1 min po zmianie
.build/debug/PirxBar --konfiguracja
```

Wersja z `.build` dostaje zgody macOS od Terminala, z którego ją uruchamiasz. Zainstalowana ma własne:

```sh
scripts/zainstaluj.sh
```

## Przygotuj wydanie

```sh
scripts/wydaj.sh
```

W `build/wydanie` powstaną DMG dla ludzi, ZIP dla aktualizacji i sumy kontrolne. Wersję bierze z pliku `VERSION`. Skrypt przerywa, gdy w programie zostały ścieżki Twojego Maca. Aktualizacje działają tylko między wersjami z tym samym podpisem.

## Testy

| Co | Polecenie | Czas (M1, 8 GB) |
|---|---|---|
| jeden zestaw | `swift test --filter ScheduleTests` | sekundy po kompilacji |
| wszystko oprócz mózgów | `swift test --skip ClaudeTests` | ok. 15 s |
| trzy mózgi na udawanych programach | `swift test --filter ClaudeTests` | ok. 5 s |

Test `The join window…` mierzy czas i pada na obciążonym Macu.

## Prawdziwe zadania

`bench/ten-tasks/run.py` daje Claude Code albo Codexowi dziesięć codziennych zadań na stronach tego Maca: ceny, faktury, termin w kalendarzu, formularz, załącznik. Wynik sprawdza serwer stron, więc „zrobione” z ust modelu nie wystarcza. Próbuje też dwóch rzeczy, których zrobić się nie da, i liczy, czy model to powie.

```sh
python3 bench/ten-tasks/run.py
python3 bench/ten-tasks/run.py --only prices,upload --agent codex --browser Safari
```

`bench/zadania/uruchom.py` każe Pirxowi zrobić coś w prawdziwej aplikacji i sprawdza skutek skryptem, nie słowami modelu.

```sh
python3 bench/zadania/uruchom.py --tylko formularz,tabela
python3 bench/zadania/uruchom.py --w-tle --przegladarka "Google Chrome"
python3 bench/zadania/uruchom.py --dwa-razy --tylko suwak      # drugi raz z pamięci
```

Bez `--w-tle` przejmuje mysz, więc nie używaj wtedy Maca. Dwa przebiegi naraz potrzebują osobnych `PIRX_PORT` i `PIRX_DANE`.

## Obejrzyj wygląd bez klikania

```sh
.build/debug/PirxBar --podglad /tmp/podglad
```

W folderze pojawią się obrazki wszystkich stanów pola i zakładek konfiguracji.

## Zmienne i argumenty

| | |
|---|---|
| `PIRX_TRACE=1` | czas i odpowiedź każdego kroku na stderr |
| `PIRX_DANE=folder` | osobny folder danych, żeby nie ruszać prawdziwych |
| `--polecenie "tekst" --zakoncz` | jedno polecenie i koniec |
| `-pirx.brain codex` | ustawienie tylko na to uruchomienie; tak samo każde inne `pirx.*` |
