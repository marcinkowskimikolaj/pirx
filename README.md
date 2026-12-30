<p align="center"><img src="assets/ikona/pirx.png" width="104" alt="Pirx icon"></p>
<h1 align="center">Pirx</h1>
<p align="center"><strong>AI that works your Mac for you.<br>Plug it into Claude Code or Codex, and it works straight from your conversation.</strong></p>
<p align="center"><a href="https://github.com/marcinkowskimikolaj/pirx/releases/latest"><b>Download</b></a> · <a href="docs/en/start.md">First five minutes</a> · <a href="docs/en/mcp.md">Plug it into your AI</a> · <a href="docs/en/README.md">All guides</a> · <a href="CHANGELOG.en.md">What's new</a> · <a href="README.pl.md">Po polsku</a></p>
<p align="center">
  <a href="docs/en/mcp.md"><img alt="MCP server built in" src="https://img.shields.io/badge/MCP%20server-built%20in-B5532A"></a>
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-1D1D1F">
  <img alt="Apple silicon" src="https://img.shields.io/badge/Apple%20silicon-required-1D1D1F">
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-1D1D1F"></a>
  <a href="https://glama.ai/mcp/servers/marcinkowskimikolaj/pirx"><img alt="Pirx on Glama" src="https://glama.ai/mcp/servers/marcinkowskimikolaj/pirx/badges/score.svg"></a>
  <a href="https://mcpservers.org/servers/marcinkowskimikolaj/pirx"><img alt="Listed on mcpservers.org" src="https://mcpservers.org/badge.svg"></a>
</p>

> **macOS says "Pirx" can't be opened?** That's expected: Pirx isn't notarized by Apple yet (no paid developer certificate). Click **Done**, then go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**. You do this once. Prefer Terminal: `xattr -dr com.apple.quarantine /Applications/Pirx.app`

![Pirx works in the windows behind while you type in yours](docs/obrazy/banner.en.png)

Type or say what should happen. Pirx reads the window, plans the steps and does them in the apps you already use: it clicks, types, switches and checks the result. Meanwhile you go on with your own work. Free, open source, with the model you choose.

![Someone writes a note while Pirx unsubscribes them from five newsletters in the window behind](docs/obrazy/praca-w-tle.en.gif)

<p align="center"><sub>"Unsubscribe me from all newsletters in this inbox". Real speed, on a test page.</sub></p>

## Straight from your conversation with Claude Code or Codex

![You talk, the AI asks Pirx, Pirx clicks behind your windows, the AI sees the result](docs/obrazy/mcp.en.png)

You are talking to Claude Code, Codex or the Claude app and something has to be clicked: a setting, a form, an app without an API. Ask for it in the same conversation. The AI does it through Pirx and talks on. Pirx has an MCP server inside: a plug your AI understands. Connect it once, and from then on you just write.

![Claude Code switches the Mac to dark mode in System Settings](docs/obrazy/claude-code.en.gif)

<p align="center"><sub>"Switch my Mac to dark mode". Real speed.</sub></p>

This is what it looks like in a terminal. You write plain sentences, and the AI calls Pirx by itself:

```text
> Work out 17 percent of 340 in Calculator on my Mac
  pirx: open Calculator, steps, done
  Calculator shows 57.8.

> Now add 100 to that
  pirx: steps, look, steps, done
  With 100 added, Calculator shows 157.8.
```

**[Install Pirx](#install), then paste this into Claude Code or Codex. It connects itself:**

```text
Connect yourself to Pirx, the app that clicks on my Mac.
Your instructions are here: https://github.com/marcinkowskimikolaj/pirx/blob/main/docs/dla-ai.md
Read them, do all that is needed, check the connection and tell me what comes next.
```

Already in Pirx? Go to Settings › **Add-ons** › Claude Code and Codex:

- **Copy for your AI** gives you a text to paste, or
- **Connect** next to a program does it in one click. This is the easiest way for the Claude app.

There you also choose **how much you allow**: only reading, asking you about important steps, or working without questions. If you pasted the text from this page, Pirx asks the first time your AI turns up: click **Allow**. Prefer the terminal? The first command is for Claude Code, the second for Codex:

```sh
claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

Start a new session and ask, for example:

- "Move my Dock to the left and switch to dark mode."
- "Turn on tap to click for my trackpad."
- "Open the page we have just built in Safari, fill in the form and tell me what does not work."
- "Put the three dates from this conversation into Calendar."
- "Write the summary of this chat into a new note in Notes."
- "Unsubscribe me from the newsletters in the inbox I have open in Safari."

The AI you are already talking to does the work itself. Nothing is handed over to a second model, so nothing you said gets lost.

### What your AI gets

![Claude Code, Codex, the Claude app and other MCP clients connect to Pirx, and Pirx works in the browser, System Settings, Apple apps and your other apps](docs/obrazy/mcp-mapa.en.png)

| | |
|---|---|
| **Windows** | `look` `open` `wait` `screenshot` |
| **Clicking and typing** | `steps` `click` `type` `set` `press` `select` `move` `scroll` `draw` `script` |
| **Accounts, passwords unseen** | `accounts` `sign_in` `new_account` `confirm` `mail` |
| **Help** | `files` `choose_file` `saved` `show` `hand_over` `done` |

That is 25 tools. The server is local: no key, no account, no network port. [What each tool does, other MCP clients](docs/en/mcp.md) · [Everything about connecting your AI](docs/en/claude-code-codex.md) · [Pirx on Glama, the MCP directory](https://glama.ai/mcp/servers/marcinkowskimikolaj/pirx)

## Install

Paste this into Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
```

It downloads the latest release, checks its checksum and signature, puts Pirx into Applications and opens it. macOS does not stop it this way, and it asks for no password. [Read the script first](install.sh), if you like.

The first run takes it from there. macOS asks for one permission, Accessibility. Then you choose a model and, if you like, a voice, and give Pirx a first task.

**Without Terminal:**

1. [Download the DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest), open it and drag Pirx onto the Applications folder (Aplikacje).
2. Open Pirx. macOS stops it, because Pirx has no paid Apple certificate. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**. You do this once.

Pirx asks to see the screen only when you first need it, and shows [what to drag where](docs/en/part-of-the-screen.md#the-first-time).

You need a Mac with Apple silicon and macOS 15 or later. To build it yourself, see [Building and testing](docs/en/development/building.md). To update or remove Pirx, see [Updating and uninstalling](docs/en/uninstall.md).

## You choose the brain

![Claude, GPT through Codex, your own model, or Pirx's model on this Mac](docs/obrazy/modele.en.png)

| Model | What you need | Cost |
|---|---|---|
| Claude | [Claude Code](https://code.claude.com/docs/en/setup), signed in | your subscription |
| GPT | [Codex](https://developers.openai.com/codex/cli), signed in | your subscription |
| Pirx's model on this Mac | macOS 27 and 5 GB of disk space | free, nothing leaves the Mac |
| Your own model | the address of an OpenAI-compatible API, also [Ollama](https://ollama.com/download) and LM Studio | set by the provider |

The model has to support tool calling. [The model on this Mac and your own](docs/en/own-model.md)

## What it does

| | |
|---|---|
| **Does it for you** | "Fill in this form with my details", "archive the offers in this inbox" |
| **Works in the background** | You type or watch a film while it clicks behind. [How](docs/en/background.md) |
| **Draws** | "Draw a house in Excalidraw". It moves the pen in a window behind yours |
| **Attaches and saves files** | "Attach the rental agreement to the mail", "save this in Documents". In the background too. [How](docs/en/everyday.md#files) |
| **Signs in and opens accounts** | It fills in passwords from its own keychain; the model never sees them. [How](docs/en/accounts.md) |
| **Listens and speaks** | Speech to text on your Mac, without the internet. [How](docs/en/voice.md) |
| **Works for Claude Code, Codex and the Claude app** | They click on your Mac in the middle of a conversation, over MCP. [How](docs/en/claude-code-codex.md) |
| **Learns from you** | "Watch me do it": you show it once, then say "Invoice Nowak". [How](docs/en/saved-requests.md#show-pirx-how-you-do-it) |
| **Remembers the way** | A saved request can run without the model the second time, also for the next client or file: "Invoice Nowak". [How](docs/en/saved-requests.md) |
| **Runs at set times** | "Every Monday at 9 summarise my mail", "every hour check for an answer". [How](docs/en/saved-requests.md#set-a-time) |
| **Starts with a new file** | "When a new PDF appears in Downloads, add it in the portal". [How](docs/en/saved-requests.md#run-it-for-every-new-file) |
| **Clicks by number** | "Show numbers", then "seven". No mouse, no model. [How](docs/en/everyday.md#click-by-number) |
| **Shows what it took** | For each task: how much of your limit it used, what left the Mac and to whom. [How](docs/en/permissions.md#what-leaves-the-mac) |
| **Does several things at once** | "Separately: find a hotel" starts beside what it is doing. [How](docs/en/several-tasks.md) |
| **Shows where to click** | It marks one place, waits for you and marks the next. [How](docs/en/step-by-step.md) |
| **Answers about a part of the screen** | Draw around a chart or a scan and ask. [How](docs/en/part-of-the-screen.md) |
| **Follows your rules** | In any app or site it can do things your way. [How](docs/en/places.md) |
| **Uses your services** | Gmail, Notion or your own MCP server, when Claude does the thinking. [How](docs/en/add-ons.md) |
| **Keeps watch** | "Let me know when the download is done". [How](docs/en/keeping-watch.md) |

![You show an invoice for one client once, and Pirx repeats it for the next ones without asking a model](docs/obrazy/powtorz.en.png)

![Pirx sorts nine files in Finder into three folders](docs/obrazy/finder.en.gif)

<p align="center"><sub>"Tidy up this folder: pictures to Photos, PDFs to Documents, text files to Notes". Real speed.</sub></p>

## Passwords stay with you

![The agent asks to sign in, Pirx checks the address and fills in the password from its own keychain, the agent sees only "signed in"](docs/obrazy/konta.en.png)

Pirx has an encrypted keychain of its own, so the accounts of your agent stay apart from your passwords; one click moves an account to Apple's keychain. It gives a password only to the site the account belongs to. Before anything reaches the model, it cuts out what the vault holds, and it withholds a picture of a page that shows a password. [How it works](docs/en/accounts.md)

![Pirx opens an account in a shop and fills in a generated password](docs/obrazy/konto.en.gif)

<p align="center"><sub>"Create an account for me in this shop". The password is made and kept in Pirx. Real speed, on a test page.</sub></p>

## How it works

![Request, window as text, plan, steps, check](docs/obrazy/jak-dziala.en.png)

Pirx reads the window as text, not as an image, so it hits the exact control. It uses a picture only where there is no text. [From request to click](docs/en/how-it-works.md)

## Use it

![The settings window: a field for the request, model, voice and permissions](docs/obrazy/konfiguracja.en.png)

| To | Do |
|---|---|
| type a request | tap ⌥ Space |
| say it | hold ⌥ Space |
| add something while it works | ⌥ Space again |
| ask about a part of the screen | ⇧⌥ Space |
| stop | Esc; twice while it works in the background |
| open Settings | Pirx icon in the menu bar › Settings… |

The app speaks English and Polish, and you can give requests in any language. Change the language under About Pirx.

## Before you start

**Your request and the text of the window go to the model you choose.** If nothing may leave the Mac, use a model on the Mac. Pirx itself collects nothing; once a day it asks GitHub for a new version, which you can turn off.

![What Pirx does by itself, what it asks about and what it never touches](docs/obrazy/zgody.en.png)

These limits guard against mistakes; they do not isolate Pirx from the rest of your Mac. [Permissions and limits](docs/en/permissions.md) · [SECURITY.md](SECURITY.md)

## Help

Something does not work? See [Troubleshooting](docs/en/troubleshooting.md), [open an issue](https://github.com/marcinkowskimikolaj/pirx/issues) or write to mikolaj@simplify.com.pl. Want to change something? [CONTRIBUTING.md](CONTRIBUTING.md).

Pirx grew out of [Skyfall](https://github.com/PycKamil/skyfall) by Kamil Pyć, who also made [the model on this Mac](https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai). Thank you, Kamil! Other ideas and libraries are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). License: [MIT](LICENSE).
