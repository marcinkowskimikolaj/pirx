# The MCP server inside Pirx

[Po polsku](../mcp.md)

Pirx works on its own, with its own field for requests. It also has an MCP server inside. Plug it into Claude Code, Codex or another AI, and Pirx works straight from your conversation: you write as usual, and the AI reaches for its 25 tools by itself. MCP (Model Context Protocol) is the common way for AI programs to use other programs.

![Claude Code, Codex, the Claude app and other MCP clients connect to Pirx, and Pirx works in the browser, System Settings, Apple apps and your other apps](../obrazy/mcp-mapa.en.png)

## Connect

The easiest way: Settings › **Add-ons** › **Copy for your AI**, then paste it into your AI. [Every way, step by step](claude-code-codex.md)

Claude Code and Codex in the terminal:

```sh
claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

Another MCP client. Most take this form:

```json
{
  "mcpServers": {
    "pirx": {
      "command": "/Applications/Pirx.app/Contents/MacOS/Pirx",
      "args": ["--mcp"]
    }
  }
}
```

It is a local (stdio) server. It opens no network port and needs no key and no account. If Pirx is not running, it starts by itself.

## Tools

### Windows

| Tool | What it does | Read-only |
|---|---|---|
| `look` | reads a window as text; every button and field has an id, such as `[e12]` | yes |
| `open` | opens an app, an address, a file or a pane of System Settings |  |
| `wait` | waits until a text shows up in the window or goes away | yes |
| `screenshot` | takes a picture of a window that has no text; needs access to the screen | yes |

### Clicking and typing

| Tool | What it does | Read-only |
|---|---|---|
| `steps` | does several steps in one call and says once what came of them; it can also open a page and choose a file, so the same work on many pages fits in one call |  |
| `click` | clicks a control, a menu command or a point in a picture |  |
| `type` | types into a field |  |
| `set` | sets a slider, a list, a switch or a field |  |
| `press` | presses a key or a shortcut |  |
| `select` | selects a given text in a field |  |
| `move` | drags one thing onto another, such as a file onto a folder |  |
| `scroll` | scrolls; with `text`, until that text shows |  |
| `draw` | draws lines with the mouse button held, also in the background; without `id` across the picture of the window |  |
| `script` | runs AppleScript inside one app, when there is much to change |  |

### Accounts

| Tool | What it does | Read-only |
|---|---|---|
| `accounts` | lists what Pirx can sign in to; no passwords | yes |
| `sign_in` | fills in login and password, only on the site of that account |  |
| `new_account` | signs up and keeps the generated password in the vault |  |
| `confirm` | fills in a code from the authenticator or the mail, opens a confirmation link |  |
| `mail` | reads the agent's own mailbox, the last 7 days; codes are left out | yes |

### Help

| Tool | What it does | Read-only |
|---|---|---|
| `files` | finds files by name | yes |
| `choose_file` | picks a file in the window that asks for one, or saves under a name, also in the background |  |
| `saved` | does a [saved request](saved-requests.md) of the person the way it is known, such as "Invoice Nowak"; without a name it lists them |  |
| `show` | marks a place on the screen with a note; changes nothing | yes |
| `hand_over` | hands you a step only you may do | yes |
| `done` | ends the work, shows the result and closes the pages the session opened. `keep_open` leaves them, `save_as` keeps the work as a [request](saved-requests.md) | yes |

## One task from the inside

```json
{ "name": "open", "arguments": { "app": "Calculator" } }
{ "name": "steps", "arguments": { "steps": [
  { "do": "click", "name": "3" }, { "do": "click", "name": "4" }, { "do": "click", "name": "0" }
] } }
{ "name": "done", "arguments": { "text": "Calculator shows 340." } }
```

`look` and `open` return the window as text, so the AI does not guess a place from a picture. After every step it hears what has changed.

## Good first requests

- "Switch the Mac to dark mode and put the Dock on the left."
- "Open the page we have just built in Safari, go through the form and fix in the code what does not work."
- "Tidy up my Downloads folder: pictures in one place, PDFs in another."
- "Put the table from this conversation into Numbers."

## Limits

- At the first request Pirx asks whether this AI may work on your Mac. Then you choose **Read only**, **Ask** or **Don't ask**.
- Payments and closing an account always wait for your click.
- Pirx fills in passwords. The AI never sees them.
- The "I am not a robot" test is for the person. The AI is told to ask them.
- Terminal and password managers are off limits.
- Two sessions can work at a time.
- It guards against mistakes; it is no sandbox. [Permissions and limits](permissions.md)

For your AI: [the guide to connect itself](../dla-ai.md).
