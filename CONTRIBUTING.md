# Contributing

[Po polsku](CONTRIBUTING.pl.md)

Build and test instructions are in [Building and testing](docs/en/development/building.md), the map of the code in [Architecture](docs/en/development/architecture.md).

## Before you open a pull request

1. `cd swift && swift test --skip ClaudeTests && swift test --filter ClaudeTests` pass.
2. New behaviour has a test, and a change to how Pirx acts was tried on a real app with `bench/zadania/uruchom.py`.
3. `scripts/spis.py --sprawdz` passes: the reference is generated from the code and every link leads somewhere.
4. The guide that describes the behaviour changes in the same pull request.

## Conventions

- **Languages.** The app speaks Polish and English. Texts are written in Polish in the code, inside `L("…")`, and `assets/jezyki/en.json` holds the English, with `{}` where a value goes. A text without its English fails `AppLanguageTests`. For another language add `assets/jezyki/<code>.json` and a case in `PirxCore/AppLanguage.swift`, where the file is read, and in the choice in `InfoPage.swift`. The engine (`PirxCore`, `PirxSession`), its comments and commit messages are English. `PirxBar` is commented in Polish.
- **Every step that changes something goes through `runStep`.** The questions and refusals live there.
- **Every question to another app has a time limit.** Apps freeze.
- **Comments say why.** What the code does is in its names.
- **Accepted look.** The field at the top of the screen stays as it is. Settings follow `Look.swift`.
- **Numbers come from a run,** with the date, the machine and how many tries.

## Commits

One change each, in the imperative: "Read buttons below the fold in Chrome".
