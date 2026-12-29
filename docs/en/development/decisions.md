# Decisions

[Po polsku](../../rozwoj/decyzje.md)

One paragraph each: what we chose, why and what we give up.

**A subscription instead of a key.** Pirx starts the Claude or Codex program that the person is signed in to. There is no bill for each question. The price is dependence on someone else's program and its limit. Since December 2026 you can also give your own model address.

**Text instead of screenshots.** The window tree is faster, cheaper and hits an exact button. The price is apps that do not describe their windows. For them there is a picture and text recognition.

**Consent only by a real click.** We rejected consent after a countdown and a mode in which a request from the field asks about nothing, not even sending, although similar projects have them. Nobody can take back a sent mail.

**Remembered ways only with the model's consent and only for saved requests.** Repeating every task mechanically would break those that depend on what is on the screen.

**Work in the background on private macOS functions.** The public ones are not enough: Safari ignores text sent to a window underneath. The risk: Apple may change them. So they are all in one file, and without them only this feature is off.

**No running ahead of the model.** We measured on 2026-12-26: writing out six steps takes 0.7 s of a 5 s task. The gain would be smaller than the cost of upkeep.

**Interface in Polish and English, engine in English.** People from all over the world read and fix the engine code. Interface texts are written in Polish in the code, inside `L("…")`, and the English ones are in `assets/jezyki/en.json`. This way the code reads like the window, and a translation is fixed without touching the code. The price is a restart after changing the language. `AppLanguageTests` catches a missing translation.

**One signature instead of a paid certificate.** Pirx is free and has no Apple Developer account. At the first opening macOS asks for a confirmation in System Settings, but we check updates ourselves: a new version must have the same signature as the installed one.

**Work in the background watches the window and the tab.** An app has one window that gets the keys. When the person moves to another, the work stays in its own, and only the keys wait. One event changed this: a step landed in someone's mail open in a second window of the same browser.
