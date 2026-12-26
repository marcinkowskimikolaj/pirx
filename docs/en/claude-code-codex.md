# Pirx for Claude Code and Codex

[Po polsku](../przewodniki/inni-agenci.md)

You work in the terminal with Claude Code or Codex and something has to be set on the Mac: the Dock, the trackpad, an app's preferences, a form on a site. The session does it itself through Pirx, in the background, and you stay in the terminal.

![Claude Code switches the Mac to dark mode through Pirx](../obrazy/claude-code.gif)

## Connect once

1. Settings › **Add-ons** › Claude Code and Codex: choose how much you allow.

   | Mode | What it means |
   |---|---|
   | **Off** | no session uses Pirx |
   | **Read only** | a session sees windows and touches nothing |
   | **Ask** | you click to allow a new app, and sending, deleting and buying |
   | **Don't ask** | they do what you ask in the terminal without questions; you confirm only payments and closing an account |

2. The programs now show below: Claude Code, Codex and the Claude app for Mac. Click **Connect** next to those you use. Open the Claude app again afterwards.
3. Start a new session and just ask:

   > Move my Dock to the left and turn off the animation of opening apps.

Prefer the terminal? `claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp` or `codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp` does the same. Add any other program that supports MCP with the same command.

## What it looks like

- The session reads the window and decides on the steps itself. There is no second model in between, and every step comes back with what has changed.
- A bar in the corner of the screen shows the name of the session and what it is doing. Your own Pirx (⌥ Space) stays free. Two sessions can work at a time.
- **Add more** in the bar adds to the work. The session gets it with its next answer.
- **Stop**, or Esc twice, ends it. The session is then told to ask you in the terminal what to do next.
- If Pirx is not running, it starts by itself.

## What it asks about in "Ask"

| What | How |
|---|---|
| The first time in an app | you click "Always" or "Just once". These permissions are separate from your own |
| Sending, deleting, buying | always your click |
| Settings: appearance, Dock, keyboard, trackpad, mouse, sound, wallpaper, displays, notifications, focus | no question for each change |
| Settings: Wi-Fi, Bluetooth, network, battery, Siri, accessibility, login, updates | a click for each change |
| Settings: privacy, passwords, Touch ID, accounts, sharing and anything Pirx does not know | only you change it. The session opens the right place and waits |
| Terminal, password managers | never |

## Fewer questions in the terminal itself

Claude Code and Codex also ask about tools themselves, whatever Pirx does. You can turn that off for Pirx alone:

- **Claude Code**: at the first question choose not to be asked again, or add `mcp__pirx` to `permissions.allow` in `~/.claude/settings.json`.
- **Codex**: in `~/.codex/config.toml`, under `[mcp_servers.pirx]`, add `default_tools_approval_mode = "approve"`. Without it `codex exec` refuses clicks, because there is nobody to ask.

## When something does not work

- **The session does not see Pirx.** Tools load when a session starts: begin a new one. In Claude Code check with `/mcp`.
- **"Pirx is not running, or coding agents are turned off".** The choice under Add-ons is **Off**.
- **A step is "still waiting".** Pirx's bar has a question for you.
