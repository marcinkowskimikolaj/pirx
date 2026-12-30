# From request to click

[Po polsku](../pojecia/jak-dziala.md)

Pirx reads windows as text, not as an image. That is why it clicks an exact button and not a spot in a picture.

![Request, window as text, plan, steps, check](../obrazy/jak-dziala.en.png)

```mermaid
sequenceDiagram
    participant You
    participant Pirx
    participant M as Brain (Claude, Codex, a model on this Mac, your own)
    participant App
    You->>Pirx: request
    alt short command, such as "new tab"
        Pirx->>App: at once
    else saved request with a known way
        Pirx->>App: the same steps as last time
    else everything else
        Pirx->>App: reads the window through Accessibility
        Pirx->>M: request and text of the window
        loop until done
            M->>Pirx: steps
            Pirx->>Pirx: checks them and asks you when needed
            Pirx->>App: click, text, script
            Pirx->>M: what has changed in the window
        end
    end
    Pirx->>You: answer
```

When [Claude Code, Codex or the Claude app](claude-code-codex.md) works through Pirx, that session is the brain. Pirx does its steps and sends back what has changed.

## Four ideas behind it

**Controls, not pixels.** macOS gives apps a list of what is in a window: buttons, fields, rows. Each gets a short number, such as `[e12]`, and the model uses that number. A picture is used only where there is no text: drawings, maps, games.

**Several steps at once.** The model sees the whole form, so it can fill it in with one answer instead of six.

**Only what is new.** After a step the model gets what has appeared and what has gone, not the whole window again.

**The shortest way.** A menu command or a script is surer than ten clicks. Pirx can change many files or cells with one script in one app.

## On web pages

![A click on the button, text letter by letter, a calm pace, and the "I am not a robot" test handed to the person](../obrazy/na-stronach.en.png)

Pages react to a mouse and a keyboard, so there Pirx works the way a person does at one:

- **The click lands on the button itself**, with a mouse only that page can see. Your pointer stays where it is. When something lies over the button, such as a cookie banner, Pirx presses the button through Accessibility and leaves the banner alone.
- **Text up to 300 characters goes in letter by letter.** That is why suggestions, codes with a box per digit and fields that add their own spaces work. Longer text goes in piece by piece.
- **A calm pace.** At most 12 pages of one site in half a minute; the next one waits a moment.
- **The "I am not a robot" test is yours.** Pirx does not click it. It says where it waits for you and goes on afterwards. When a site asks to slow down, Pirx has the model stop and tell you.

In Safari Pirx presses buttons through Accessibility for now.

Next: [Permissions and limits](permissions.md)
