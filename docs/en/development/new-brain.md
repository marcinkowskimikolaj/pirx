# A new brain

[Po polsku](../../rozwoj/nowy-mozg.md)

A brain plans the steps. Pirx has three: `ClaudeBrain`, `CodexBrain`, `ApiBrain`. Before you write a fourth, check whether the provider has an address compatible with OpenAI. Then [your own model](../own-model.md) is enough, without code.

1. Write a class that conforms to `Brain` (`swift/Sources/PirxSession/Brain.swift`).
2. Send tool calls to `socket` with `token`. An external program runs `Pirx --mcp-own <socket>`. A class in Swift uses `ToolCalls`, like `ApiBrain`.
3. Add a case to `BrainKind` and `makeBrain` in `swift/Sources/PirxBar/Prefs.swift`.
4. Add a case to `Kind` in `ClaudeTests.swift` and a fake program next to the three that exist. All the shared scenarios will run for it too.

## What to watch out for

- After `interrupt()` the handler may say nothing more.
- `steer(_:)` has to return `false` when the turn has ended. Text that came too late has to get an answer of its own.
- Turn off the external program's own tools and servers. It should have only ours.
- Give errors in Polish and with what the person should do.
