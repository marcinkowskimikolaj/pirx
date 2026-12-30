# Reference: requests and files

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
| close tab | closes the tab |
| new tab | opens a tab |
| close window | closes the window |
| new window | opens a window |
| reload | reloads the page |
| go back | goes back |
| go forward | goes forward |
| scroll down | scrolls down |
| scroll up | scrolls up |
| again | repeats the last step |
| next tab | next tab |
| previous tab | previous tab |
| zoom in | zooms in |
| zoom out | zooms out |
| actual size | the usual size |
| undo | undoes |
| redo | redoes |
| copy | copies |
| paste | pastes |
| cut | cuts |
| select all | selects all |
| save | saves |
| print | prints |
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
