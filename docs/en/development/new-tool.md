# A new tool

[Po polsku](../../rozwoj/nowe-narzedzie.md)

A tool is something the brain can call, for example `click` or `wait`. Add one only when it cannot be done with the existing ones: the model reads every tool description with every request.

1. Add a case to `AgentCall.Tool` in `AgentLink.swift` and the fields it needs.
2. Describe it in `AgentRelay.ownTools`. The description says when to use it, not how it works. Outside agents get it separately, in `tools`.
3. Read the new fields in `AgentRelay.readOwn`.
4. Carry it out in `answerOwn` in `ClaudeTurn.swift`. A step that changes something has to go through `runStep`: the permission gates are there.
5. The compiler will show the other places that list the tools.
6. Add a test with a fake brain in `ClaudeTests.swift` and a task in `bench/zadania`.
7. If the model should use it more than rarely, add one sentence to `BRAIN_INSTRUCTIONS`.
