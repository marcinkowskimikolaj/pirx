# Architecture

[Po polsku](../../rozwoj/architektura.md)

Pirx is a thin app (`PirxBar`) on an engine (`PirxSession`, `PirxCore`). The engine knows nothing about the field, the settings or the language of the interface.

```mermaid
flowchart TD
    Bar["PirxBar<br/>field, voice, settings"] --> Session["PirxSession<br/>task loop, brains, tools"]
    Session --> Core["PirxCore<br/>reading windows, elements, safety"]
    Brain["Claude Code / Codex"] -. "MCP over a socket" .-> Session
    Api["ApiBrain"] --> Session
    Agent["session in a terminal, --mcp"] -. socket .-> Session
```

| Module | Responsible for | Start at |
|---|---|---|
| `PirxBar` | everything you see and hear, in Polish and English | `App.swift` |
| `PirxSession` | one task from request to answer | `ClaudeTurn.swift`, `RealSession.swift` |
| `PirxCore` | pure functions: window as text, permission rules, quick requests | `WindowText.swift`, `PolishWords.swift` |

## The way of one step

1. The brain calls a tool. It arrives as an `AgentCall` over the socket to `answerOwn`.
2. `runStep` turns the element number into an element and makes a plan.
3. Gates, always in this order: forbidden app → question about the app → step that cannot be undone → the element is still there and is the same one.
4. `performLiveAction` acts: first through Accessibility, only then with a mouse or keyboard event.
5. `waitForSettle` waits until the window goes quiet. The brain gets the difference (`turn.news`).

No path goes around point 3: not remembered steps, not a session from a terminal, not your own model.

## A session from a terminal

`Pirx --mcp` is only a relay (`AgentRelay`): it clicks nothing itself, because a program started from a terminal would have the terminal's permissions.

1. The first call sends `begin` to `agents.sock` of the running Pirx. That one starts its own copy with `--gosc` and gives back the path of its socket.
2. The copy runs one long request. Instead of Claude the brain is `GuestBrain`, that is, nobody: the session gives the steps. So the gates, the bar and Esc are the same.
3. A step longer than 50 s answers that it still waits, and `wait` picks up the result. Codex breaks off a call after a minute.
4. `done`, the end of the session, a person or 10 minutes of silence closes the copy. The next call starts a new one.

A guest's permissions are kept in a separate settings suite, `pl.simplify.pirx.goscie`.

## Work in the background

An app underneath usually does not take keys. `Behind.swift`:

- sends events straight to the program (`postToPid`) with the window number and a position counted from its corner,
- tells the window itself that it has the keyboard, without bringing it to the front,
- turns ⌘ shortcuts into menu commands,
- when the app jumps up by itself, gives the front back to the one the person is in.

Two of these macOS functions are private. They are loaded by name; when they disappear from the system, work in the background stops working and the rest stays.

## Pages

`PageInput.swift` clicks and types on a page with events sent to the browser alone: move, press, release, and text up to 300 characters key by key. Before a click `AXActions.isOnTop` checks that nothing lies over the button, and `unclippedFrame` brings one that is hidden in a panel into view. `SitePace` keeps the pace. `PageChallenge.swift` recognises a test for people and a plea to slow down: `runStep` then does not click the test, and the model is told about it.

## Remembered ways

`Recipes.swift` saves steps by the role and name of an element. A way is lost when a step lands on a place in a picture, a field without a name or a password. Replay goes through `runStep`, so the questions and checks are the same.

What the person shows gives the same steps: `Watching.swift` watches clicks and fields, and `Lesson.swift` makes a way of them. It reads what is under the mouse ahead of time, because it hears of a click only after it.

## Time

Most of a task is waiting for the model, therefore:

- one `steps` call instead of many,
- after a step only what has changed,
- requests that can be recognised without the model go at once (`PolishWords.swift`).

Apps can hang, so every question to another program's window has a time limit. Adding a new one? Set `axMessagingTimeout`.
