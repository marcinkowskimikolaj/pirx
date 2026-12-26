<p align="center"><img src="assets/ikona/pirx.png" width="104" alt="Pirx icon"></p>
<h1 align="center">Pirx</h1>
<p align="center"><strong>AI that works your Mac for you. Free, open source, with the model you choose.</strong></p>
<p align="center"><a href="https://github.com/marcinkowskimikolaj/pirx/releases/latest"><b>Download</b></a> · <a href="docs/en/start.md">First five minutes</a> · <a href="docs/README.md">All guides (Polish)</a> · <a href="CHANGELOG.md">Changes (Polish)</a> · <a href="README.md">Po polsku</a></p>

![Pirx works in the windows behind while you type in yours](docs/obrazy/banner.en.png)

Type or say what should happen. Pirx reads the window, plans the steps and does them in the apps you already use: it clicks, types, switches and checks the result. Meanwhile you go on with your own work.

![Someone writes a note while Pirx unsubscribes them from five newsletters in the window behind](docs/obrazy/praca-w-tle.gif)

<p align="center"><sub>"Unsubscribe me from all newsletters in this inbox". Real speed, on a test page.</sub></p>

## Install

1. [Download the DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest), open it and drag Pirx onto the Aplikacje (Applications) folder.
2. Open Pirx. macOS stops it, because Pirx has no paid Apple certificate. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**. You do this once.
3. The first run takes it from there: access to the Mac, model, voice, permissions and a first task.

You need a Mac with Apple silicon and macOS 15 or later. To build it yourself, see [Building and testing](docs/rozwoj/budowanie.md) (Polish).

## You choose the brain

![Claude, GPT through Codex, your own model, or Pirx's model on this Mac](docs/obrazy/modele.en.png)

| Model | What you need | Cost |
|---|---|---|
| Claude | [Claude Code](https://code.claude.com/docs/en/setup), signed in | your subscription |
| GPT | [Codex](https://developers.openai.com/codex/cli), signed in | your subscription |
| Pirx's model on this Mac | macOS 27 and 5 GB of disk space | free, nothing leaves the Mac |
| Your own model | the address of an OpenAI-compatible API, also [Ollama](https://ollama.com/download) and LM Studio | set by the provider |

The model has to support tool calling. [How to connect your own](docs/en/own-model.md)

## What it does

| | |
|---|---|
| **Does it for you** | "Fill in this form with my details", "archive the offers in this inbox" |
| **Works in the background** | You type in one app while it clicks in another |
| **Signs in and opens accounts** | It fills in passwords from its own keychain; the model never sees them. [How](docs/en/accounts.md) |
| **Listens and speaks** | Speech to text on your Mac, without the internet |
| **Works for Claude Code and Codex** | A terminal session gets hands to click with, over MCP. [How](docs/en/claude-code-codex.md) |
| **Remembers the way** | A saved request runs without the model the second time |
| **Does several things at once** | A second request starts next to the first |
| **Shows where to click** | It marks one place, waits for you and marks the next |
| **Answers about a part of the screen** | Draw around a chart or a scan and ask |
| **Follows your rules** | In any app or site it can do things your way. [How](docs/en/places.md) |
| **Keeps watch** | "Tell me when the download is done" |

![Pirx sorts nine files in Finder into three folders](docs/obrazy/finder.gif)

<p align="center"><sub>"Tidy up this folder: pictures to Zdjęcia, PDFs to Dokumenty, texts to Notatki". Real speed.</sub></p>

## Hands for Claude Code and Codex

![Claude Code switches the Mac to dark mode in System Settings](docs/obrazy/claude-code.gif)

<p align="center"><sub>Played 1.5 times faster.</sub></p>

You talk to a session and something has to be clicked: a system setting, a form, a site without an API. The session does it itself, in the background, and gets back what has changed. There is no second model in between, so nothing of the conversation is lost.

In Settings › Add-ons › Claude Code and Codex choose how much you allow, then click **Connect**. In a new session ask, for example: "Move my Dock to the left". [More](docs/en/claude-code-codex.md)

## Passwords stay with you

![The agent asks to sign in, Pirx checks the address and fills in the password from its own keychain, the agent sees only "signed in"](docs/obrazy/konta.en.png)

Pirx has an encrypted keychain of its own, so the accounts of your agent stay apart from your passwords; one click moves an account to Apple's keychain. It gives a password only to the site the account belongs to. Before anything reaches the model, it cuts out what the vault holds, and it withholds a picture of a page that shows a password. [How it works](docs/en/accounts.md)

![Pirx opens an account in a shop and fills in a generated password](docs/obrazy/konto.gif)

<p align="center"><sub>"Open an account for me in this shop". The password is made and kept in Pirx. Real speed, on a test page.</sub></p>

## How it works

![Request, window as text, plan, steps, check](docs/obrazy/jak-dziala.en.png)

Pirx reads the window as text, not as an image, so it hits the exact control.

## Use it

![The settings window: a field for the request, model, voice and permissions](docs/obrazy/konfiguracja.en.png)

| To | Do |
|---|---|
| type a request | tap ⌥ Space |
| say it | hold ⌥ Space |
| add something while it works | ⌥ Space again |
| stop | Esc; twice while it works in the background |

The app speaks English and Polish, and you can give requests in any language. Change the language under About Pirx.

## Before you start

**Your request and the text of the window go to the model you choose.** If nothing may leave the Mac, use a model on the Mac. Pirx itself collects nothing; once a day it asks GitHub for a new version, which you can turn off.

![What Pirx does by itself, what it asks about and what it never touches](docs/obrazy/zgody.en.png)

It guards against mistakes; it is no sandbox. See [SECURITY.md](SECURITY.md).

## Help

Something does not work? [Open an issue](https://github.com/marcinkowskimikolaj/pirx/issues) or write to mikolaj@simplify.com.pl. Want to change something? [CONTRIBUTING.md](CONTRIBUTING.md).

Pirx grew out of [Skyfall](https://github.com/PycKamil/skyfall) by Kamil Pyć, who also made [the model on this Mac](https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai). Thank you, Kamil! Other ideas and libraries are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). License: [MIT](LICENSE).
