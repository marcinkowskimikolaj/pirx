# Nowe narzędzie

[In English](../en/development/new-tool.md)

Narzędzie to coś, co mózg może wywołać, na przykład `click` albo `wait`. Dodaj je tylko wtedy, gdy nie da się tego zrobić istniejącymi: każdy opis narzędzia model czyta przy każdym poleceniu.

1. Dopisz przypadek do `AgentCall.Tool` w `AgentLink.swift` i pola, których potrzebuje.
2. Opisz je w `AgentRelay.ownTools`. Opis mówi, kiedy go użyć, a nie jak działa. Obcym agentom dajesz je osobno, w `tools`.
3. Odczytaj nowe pola w `AgentRelay.readOwn`.
4. Wykonaj je w `answerOwn` w `ClaudeTurn.swift`. Krok, który coś zmienia, musi iść przez `runStep`: tam są bramki zgód.
5. Kompilator pokaże pozostałe miejsca z listą narzędzi.
6. Dopisz test z udawanym mózgiem w `ClaudeTests.swift` i zadanie w `bench/zadania`.
7. Jeśli model ma używać go częściej niż rzadko, dodaj jedno zdanie do `BRAIN_INSTRUCTIONS`.
