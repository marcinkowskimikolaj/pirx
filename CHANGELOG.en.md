# What's new

[Po polsku](CHANGELOG.md)

## 1.1.2 (29 December 2026)

- **What was typed is really in the field.** When Pirx worked in the background and opened another page, the browser could ignore the letters. Pirx said "done" and saved the form with the old value, such as an old price. Now it wakes the page before it types, and when the field has not changed, it says so and does not click on.
- **A script that changes a note or a reminder always asks first.** In an app where Pirx may already work, a script such as "in this note set the body" could go through without a question. Deleting and sending asked before as well. Changes in Finder and in documents (Numbers, Pages, Keynote, TextEdit, Excel, Word, PowerPoint) still do not ask, because they can be undone. Claude Code and Codex sessions set to "Don't ask" work without questions too.

## 1.1.1 (27 December 2026)

- **"No" and "Wait" no longer spoil a request.** "Open an account in this shop. No offers." was cut down to "Open offers.". Now Pirx takes the whole request, and still understands "Open Mail, no, Notes" as a correction.
- The English window that asks about a script no longer has a Polish word in it.
- The English README has English recordings.

## 1.1.0 (27 December 2026)

- **Attachments and "Save as" in the background.** Pirx chooses a file in the file window or saves under the name you gave, and you stay in your app. A new MCP tool: `choose_file`.
- **See what the AI did on your Mac.** "Done recently" also shows the work of Claude Code and Codex, and the arrow opens the steps.
- **The history of requests is up to you.** 30 days by default, another choice under Permissions, and **Clear** deletes it at once.
- **Pages in the background do not fall asleep.** Pirx also works on pages that load as you scroll, and takes a picture of the window while you have another app on the full screen.
- **Drawing in the background.** Lines, maps and sliders work while you are in another app, on canvases macOS does not describe as well.
- **Words heard wrong.** Under Voice you enter names that dictation gets wrong.
- **The first request after installing does not wait** for the text model macOS prepares in the background.
- **A warning about text that gives orders to an AI.** When a page has some, Pirx does not follow it and says so.
- Codex itself asks for permission to write its settings when you connect it with the pasted text.
- Signing in also works on a page you are building on this Mac (`localhost`).
- `wait` sees all of a long page and what lies under a consent window. `find` gives shorter answers. A session starts again without an error after a long break.
- Starting was checked on macOS 15, 26 and 27.

## 1.0.0 (26 December 2026)

The first public release.

- **Clicks and types in the apps on your Mac** from the field at the top of the screen, by voice, or for Claude Code, Codex and the Claude app.
- **Your AI connects itself.** Click "Copy for your AI", paste it into Claude Code or Codex, and from the next session on they click on your Mac in the middle of a conversation. The "Connect" button works too, also for the Claude app. You choose how much you allow.
- **You choose the model:** Claude and Codex on your subscription, Pirx's model on this Mac (Gemma 4 E2B by Kamil Pyć, macOS 27), or your own at an OpenAI-compatible address, Ollama and LM Studio included.
- **Work in the background.** You type in one app, Pirx clicks in another. It keeps to its own window and tab.
- **A vault for accounts.** Pirx has an encrypted keychain of its own and fills in passwords from it. It opens accounts, makes passwords (also with a button in the window) and pastes codes from mail or a 2FA app.
- **Speech without the internet.** Parakeet and Whisper run on this Mac.
- **A first run step by step** that shows what works already. At first it asks only for Accessibility. It asks to see the screen when that is first needed, and gives you an icon to drag onto the list.
- **Updates from the app** with a check of the signature.
- **In Polish and English.** The language of the app, set times and instant requests.
- **Places.** Your rules for apps and sites, maps, and hints after harder tasks.
- **Saved requests, keeping watch, and questions about a part of the screen.**
