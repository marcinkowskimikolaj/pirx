# Your AI works your Mac: Claude Code, Codex and the Claude app

[Po polsku](../przewodniki/inni-agenci.md)

You are talking to Claude or Codex and something has to be clicked on your Mac: a setting, a form, an app without an API. Ask for it in the same conversation. The AI does it through Pirx, sees what has changed and talks on.

![You talk, the AI asks Pirx, Pirx clicks behind your windows, the AI sees the result](../obrazy/mcp.en.png)

## Connect

You need [Pirx installed](start.md). Then pick one of three ways. You do it once.

### 1. Let your AI connect itself

1. Open Pirx: Settings › **Add-ons** › Claude Code and Codex.
2. Click **Copy for your AI**.
3. Paste the text into Claude Code or Codex and send it.

![The Claude Code and Codex card in Add-ons: Copy for your AI, Connect next to each program and how much you allow](../obrazy/polacz-ai.en.png)

The text points your AI to a guide inside Pirx. It reads the guide, adds Pirx, checks the connection and tells you what comes next. It may ask you to allow reading the file and running one command.

Reading this on GitHub? Copy this instead:

```text
Connect yourself to Pirx, the app that clicks on my Mac.
Your instructions are here: https://github.com/marcinkowskimikolaj/pirx/blob/main/docs/dla-ai.md
Read them, do all that is needed, check the connection and tell me what comes next.
```

After this one, Pirx asks the first time your AI turns up. Click **Allow**.

### 2. Click Connect

In the same place, click **Connect** next to Claude Code, Codex or Claude, the Mac app. When it says **Connected**, it is done. This is the easiest way for the Claude app.

### 3. Use the terminal

Claude Code:

```sh
claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

Codex:

```sh
codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

The first time your AI asks for something on your Mac, Pirx asks whether it may work there. Click **Allow**. You can change [how much you allow](#how-much-you-allow) later.

Another program that supports MCP: add a local (stdio) server with the command `/Applications/Pirx.app/Contents/MacOS/Pirx` and the argument `--mcp`. The [guide for AI](../dla-ai.md) has all of this in a form your AI can follow.

## Start

Start a **new session**, because tools load when a session begins. Quit the Claude app and open it again. Then just ask:

> Move my Dock to the left.

This is what it looks like in a terminal. You write plain sentences, and the AI calls Pirx by itself:

```text
> Work out 17 percent of 340 in Calculator on my Mac
  pirx: open Calculator, steps, done
  Calculator shows 57.8.

> Now add 100 to that
  pirx: steps, look, steps, done
  With 100 added, Calculator shows 157.8.
```

![Claude Code switches the Mac to dark mode through Pirx](../obrazy/claude-code.en.gif)

## What to ask for

- "Switch my Mac to dark mode and make the Dock smaller."
- "Turn on tap to click for my trackpad."
- "Open the page we have just built in Safari, fill in the form and tell me what does not work."
- "Put the three dates from this conversation into Calendar."
- "Write the summary of this chat into a new note in Notes."
- "Unsubscribe me from the newsletters in the inbox I have open in Safari."
- "Sign in to the shop with my account in Pirx and check where my parcel is." [Accounts](accounts.md)
- "Take me to the place in System Settings where I give this app access to the microphone."

## How much you allow

The choice appears under Settings › **Add-ons** › Claude Code and Codex once a program is connected. **Copy for your AI** and **Connect** set it to **Ask** if it was off.

| How much you allow | What it means |
|---|---|
| **Off** | Pirx does not answer their requests |
| **Read only** | they read windows and change nothing |
| **Ask** | they ask about every app and about important steps |
| **Don't ask** | they do what you ask without checking with you, sending and deleting included. You only confirm payments and closing an account |

A change works at once and ends the work in progress. To take back an app you allowed with **Always**: Settings › **Permissions** › Always allowed for terminal sessions › **Undo**.

### What "Ask" asks about

| What | How |
|---|---|
| The first time in an app | you click **Always** or **Just once**. These permissions are separate from your own |
| Sending, deleting and the like | your click. After a yes, the same button in the same app does not ask again during that piece of work |
| Paying, closing an account | your click, every time |
| Signing in, a new account or a code from [Pirx's keychain](accounts.md) | your click, every time |
| System Settings: appearance, Dock, menu bar, keyboard, trackpad, mouse, sound, wallpaper, displays, notifications, Focus | no question for each change |
| System Settings: Wi-Fi, Bluetooth, network, battery, Siri, Accessibility, login items, updates | your click |

Two things stay the same in every mode. Terminal and password managers are off limits. In System Settings, privacy, passwords, Touch ID, accounts, sharing and anything Pirx does not know are yours alone: the AI opens the right place and waits for you.

## What it looks like

- Your AI reads the window and decides on the steps itself. There is no second model in between, and every step comes back with what has changed.
- A bar in the corner of the screen shows who is asking and what is being done. Your own Pirx (⌥ Space) stays free.
- Pages open in one browser window of the session and close when it is done. Your tabs and windows stay as they are. To keep a page, say "leave it open".
- **Add more** in the bar adds to the work. Your AI gets it with the next answer.
- **Stop**, or Esc twice, ends it. Your AI is told to ask you before it goes on.
- Two pieces of work can run beside your own Pirx, counting sessions and [separate tasks](several-tasks.md) together.
- If Pirx is closed, it opens by itself.
- After 10 minutes of silence the work ends. The next request starts it again.

## See what they did

![The work of Claude Code with its steps open: a page, fields, clicks, a file and sending with the person's yes](../obrazy/historia.en.png)

Settings › **Start** › Done recently shows the work of these sessions too. The arrow opens the steps with their times. For a field you see its name, never what was typed. How long Pirx remembers it is up to you: **Permissions › History of requests**.

## Fewer questions from Claude Code and Codex

Both also ask about tools themselves, whatever you chose in Pirx. You can turn that off for Pirx alone:

- **Claude Code:** at the first question choose not to be asked again, or add `mcp__pirx` to `permissions.allow` in `~/.claude/settings.json`.
- **Codex:** in `~/.codex/config.toml`, under `[mcp_servers.pirx]`, add `default_tools_approval_mode = "approve"`. Without it `codex exec` refuses clicks, because there is nobody to ask.

## When something does not work

- **Your AI does not see Pirx.** Start a new session. In Claude Code check with `/mcp`. Quit the Claude app fully and open it again.
- **"Pirx is not running, or coding agents are turned off".** Open Pirx and check that **How much you allow** is not **Off**.
- **A step "still waits".** Pirx's bar has a question for you. Nothing is lost: the AI collects the answer afterwards.
- **"Two other tasks work beside Pirx already".** End one of them, then ask again.
- **"Pirx has no Screen Recording permission".** The AI wanted a picture of a window. Turn on **Window images** under Settings › **Permissions**. [How](part-of-the-screen.md#the-first-time)
- **It says "It is not on this Mac".** Pirx has not found the program. Use the terminal command above.

## Disconnect

Click **Disconnect** next to the program, or run `claude mcp remove --scope user pirx` or `codex mcp remove pirx`.

The connection works only on this Mac and only for your user account.
