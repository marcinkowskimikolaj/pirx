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

Next: [Permissions and limits](permissions.md)
