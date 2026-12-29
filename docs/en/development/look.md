# Look

[Po polsku](../../rozwoj/wyglad.md)

Rules for the Settings window, the first run and cards. The base is Apple's guidelines (Human Interface Guidelines), and where they give no numbers, the common part of Material 3, Fluent 2, Carbon, Atlassian and Ant Design. Code: [`Look.swift`](../../../swift/Sources/PirxBar/Look.swift).

## Character

Grey background, white panel, white cards with a thin border and one orange accent. DM Sans typeface, Lucide icons. No glows, gradients or decorations that say nothing.

## Scale

| What | Values |
|---|---|
| Spacing | 4, 8, 12, 16, 20, 24, 32, 48 |
| Rounding | 4 (key), 8 (button, field), 12 (card) |
| Type | 26 page title, 17 app name, 15 card heading, 13 body, 12 description |
| Click target | at least 28 × 28 |
| Contrast | text 4.5:1, marks and borders 3:1 |

A value outside the scale is a mistake, not an exception. The exceptions are three things set by macOS: the window buttons, the switch and the field at the top of the screen.

## Rules

- **One main button per view.** The orange one is the one that leads on. The rest is calm.
- **A button names the action:** "Connect", not "OK".
- **The name of a field stays visible** when the field is filled in.
- **An error stands next to what it is about,** and says what to do.
- **An empty page** says what will be here and where to start.
- **State does not depend on colour alone:** there is a word next to the dot.
- **Texts give a fact.** No slogans, soothing or repeating the heading.
- **We assume nothing in advance:** no model, no speech program, no way of working.

## Motion

A press answers at once. Tabs switch without animation, because they are used often. A step of the first run cross-fades in 0.2 s, and with "Reduce motion" on it changes at once.

## Before a change goes in

Look at the window at its smallest and usual size, go through it with the keyboard and VoiceOver, check the empty page, the error and a long name.
