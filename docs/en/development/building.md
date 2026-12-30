# Building and testing

[Po polsku](../../rozwoj/budowanie.md)

**Requirements:** Apple silicon and Xcode 27. The finished app runs from macOS 15. When you have several versions of Xcode, point to the right one:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

## Build and run

```sh
cd swift
swift build --product PirxBar          # about 1 min after a change
.build/debug/PirxBar --konfiguracja
```

The version from `.build` gets the macOS permissions of the Terminal you start it from. The installed one has its own:

```sh
scripts/zainstaluj.sh
```

## Prepare a release

```sh
scripts/wydaj.sh
```

`build/wydanie` will hold a DMG for people, a ZIP for updates and checksums. The version comes from the `VERSION` file. The script stops when paths of your Mac are left in the program. Updates work only between versions with the same signature.

## Tests

| What | Command | Time (M1, 8 GB) |
|---|---|---|
| one suite | `swift test --filter ScheduleTests` | seconds after compiling |
| everything but the brains | `swift test --skip ClaudeTests` | about 15 s |
| three brains on fake programs | `swift test --filter ClaudeTests` | about 5 s |

The test `The join window…` measures time and fails on a busy Mac.

## Real tasks

`bench/ten-tasks/run.py` gives Claude Code or Codex ten everyday tasks on pages of this Mac: prices, invoices, a date in a calendar, a form, an attachment. The server of the pages checks the result, so a model that only says "done" does not pass. Two of the things asked for cannot be done, and it counts whether the model says so.

```sh
python3 bench/ten-tasks/run.py
python3 bench/ten-tasks/run.py --only prices,upload --agent codex --browser Safari
```

`bench/zadania/uruchom.py` tells Pirx to do something in a real app and checks the result with a script, not with the model's words.

```sh
python3 bench/zadania/uruchom.py --tylko formularz,tabela
python3 bench/zadania/uruchom.py --w-tle --przegladarka "Google Chrome"
python3 bench/zadania/uruchom.py --dwa-razy --tylko suwak      # second time from memory
```

Without `--w-tle` it takes over the mouse, so do not use the Mac then. Two runs at once need separate `PIRX_PORT` and `PIRX_DANE`.

## See the look without clicking

```sh
.build/debug/PirxBar --podglad /tmp/podglad
```

The folder will get pictures of all states of the field and of the Settings tabs.

## Variables and arguments

| | |
|---|---|
| `PIRX_TRACE=1` | time and answer of every step on stderr |
| `PIRX_DANE=folder` | a separate data folder, so the real one is left alone |
| `--polecenie "text" --zakoncz` | one request and quit |
| `-pirx.brain codex` | a setting for this run only; the same for any other `pirx.*` |
