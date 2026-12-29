# Nowy mózg

[In English](../en/development/new-brain.md)

Mózg planuje kroki. Pirx ma trzy: `ClaudeBrain`, `CodexBrain`, `ApiBrain`. Zanim napiszesz czwarty, sprawdź, czy dostawca nie ma adresu zgodnego z OpenAI. Wtedy wystarczy [własny model](../przewodniki/wlasny-model.md), bez kodu.

1. Napisz klasę zgodną z `Brain` (`swift/Sources/PirxSession/Brain.swift`).
2. Wywołania narzędzi kieruj na `socket` z `token`. Program zewnętrzny uruchamia `Pirx --mcp-own <gniazdo>`. Klasa w Swifcie użyje `ToolCalls`, tak jak `ApiBrain`.
3. Dodaj przypadek do `BrainKind` i `makeBrain` w `swift/Sources/PirxBar/Prefs.swift`.
4. Dodaj przypadek do `Kind` w `ClaudeTests.swift` i udawany program obok trzech istniejących. Wszystkie wspólne scenariusze uruchomią się też dla niego.

## Na co uważać

- Po `interrupt()` handler nie może już nic powiedzieć.
- `steer(_:)` ma zwrócić `false`, gdy tura się skończyła. Tekst, który przyszedł za późno, musi dostać własną odpowiedź.
- Z programu zewnętrznego wyłącz jego własne narzędzia i serwery. Ma mieć tylko nasze.
- Błędy podawaj po polsku i z tym, co człowiek ma zrobić.
