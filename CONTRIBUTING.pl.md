# Współtworzenie

[In English](CONTRIBUTING.md)

Instrukcje budowania i testów są w [Budowanie i testy](docs/rozwoj/budowanie.md), mapa kodu w [Architektura](docs/rozwoj/architektura.md).

## Zanim otworzysz pull request

1. `cd swift && swift test --skip ClaudeTests && swift test --filter ClaudeTests` przechodzą.
2. Nowe zachowanie ma test, a zmiana w tym, jak Pirx działa, została sprawdzona na prawdziwej aplikacji przez `bench/zadania/uruchom.py`.
3. `scripts/spis.py --sprawdz` przechodzi: spis powstaje z kodu i każdy odnośnik dokądś prowadzi.
4. Przewodnik, który opisuje to zachowanie, zmienia się w tym samym pull requeście.

## Konwencje

- **Języki.** Aplikacja mówi po polsku i po angielsku. Teksty pisze się w kodzie po polsku, w `L("…")`, a `assets/jezyki/en.json` trzyma angielskie, z `{}` tam, gdzie wchodzi wartość. Tekst bez angielskiego odpowiednika oblewa `AppLanguageTests`. Dla innego języka dodaj `assets/jezyki/<code>.json` i przypadek w `PirxCore/AppLanguage.swift`, gdzie plik jest czytany, oraz w wyborze w `InfoPage.swift`. Silnik (`PirxCore`, `PirxSession`), jego komentarze i opisy commitów są po angielsku. `PirxBar` ma komentarze po polsku.
- **Każdy krok, który coś zmienia, idzie przez `runStep`.** Tam mieszkają pytania i odmowy.
- **Każde pytanie do innej aplikacji ma limit czasu.** Aplikacje się zawieszają.
- **Komentarze mówią dlaczego.** To, co robi kod, jest w nazwach.
- **Przyjęty wygląd.** Pole u góry ekranu zostaje takie, jakie jest. Konfiguracja trzyma się `Look.swift`.
- **Liczby pochodzą z przebiegu,** z datą, maszyną i liczbą prób.

## Commity

Jedna zmiana w każdym, w trybie rozkazującym: „Read buttons below the fold in Chrome”.
