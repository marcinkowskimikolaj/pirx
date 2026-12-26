# For coding agents

Pirx is a macOS assistant in Swift: `PirxBar` (the app, Polish) on `PirxSession` and `PirxCore` (the engine, English). Read [docs/rozwoj/architektura.md](docs/rozwoj/architektura.md) before changing how a step runs.

## Commands

```sh
cd swift
swift build --product PirxBar
swift test --filter <Suite>
swift test --skip ClaudeTests && swift test --filter ClaudeTests   # everything
../scripts/spis.py --sprawdz                                       # docs
```

## Rules

- A step that changes something goes through `runStep`. Never add a path around the consent gates.
- Never add a way to give consent other than a physical click.
- Set a messaging timeout on every new Accessibility call to another app.
- Keep `pl.simplify.pirx` as the bundle identifier: macOS ties permissions to it.
- Do not change the look of the field (`BarView.swift`) unless asked.
- `bench/zadania/uruchom.py` without `--w-tle` takes over the mouse. Ask first.
- What the person reads is Polish, in plain words.
