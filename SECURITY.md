# Security

[Po polsku](SECURITY.pl.md)

## What leaves the Mac

The request, the text of the window in front, selected text and, when text is not enough, a picture of the window go to the provider of the brain the person chose: Anthropic (Claude Code), OpenAI (Codex) or the address of their own model. With a model on this Mac none of this leaves it. The daily question to GitHub about a new version stays, says nothing about the person and can be turned off. Speech is transcribed on the Mac. The action log and saved ways stay on it. A session that does a saved request gets the names of the requests and the window the work ended in; the text of a request or the steps that are left it gets only when Pirx does not know the way or stops on it. Maps, hints and rules for places are kept on it too, and the model gets those for the place it works in.

## Boundaries the code holds

| Boundary | Where |
|---|---|
| Consent is a physical click; synthetic events are told apart and ignored | `PirxSession/RealSession.swift` |
| Irreversible words and controls ask, in Polish and English. The one exception is a terminal session set to "Don't ask" (below) | `PirxCore/Safety.swift`, `PolishWords.swift` |
| Password managers are never read or driven. Terminals and script editors are never driven, and only a request of your own can read the one in front; a session cannot | `isOffLimitsForAgents` in `PirxCore/WindowText.swift` |
| In System Settings, privacy, passwords, accounts, sharing and every unknown pane can be read but not changed; Wi-Fi, battery and the like ask each time, unless you let Claude Code or Codex work on their own | `SettingsPane` in `PirxCore/SettingsPane.swift` |
| A terminal session (Claude Code, Codex) has permissions apart from yours. Set to "Don't ask" it does what it was asked in the terminal without questions, sending and deleting included; paying and closing an account still need a click, also by Enter in a form with a button that pays. It cannot answer a question of consent, and connects only from your own user account | `GuestBrain` in `PirxSession/Guest.swift`, `AgentServer` in `PirxSession/AgentLink.swift` |
| Card numbers are not typed. Passwords come only from Pirx's own vault, a file sealed with AES-GCM whose key is in the keychain, go only to the site of the account, over HTTPS or to a page on this Mac (localhost), and are cut out of everything a model gets; password fields are blacked out in pictures | `KeyBox.swift`, `Vault.swift`, `VaultTools.swift`, `PirxCore/Screen.swift` |
| A file is attached only from the person's own folders: no hidden files, no `Library`, no whole folder, and saving never replaces a file. Pirx asks with the full path, unless the person chose to work without questions; some pages send a file as soon as it is chosen | `PirxSession/FilePanel.swift`, `FileSearch.swift` |
| An "I am not a robot" test stops Pirx, and the person does it; when a site asks to slow down, the model is told to stop and say so. On pages Pirx works in the person's own browser and changes nothing about it | `PirxCore/PageChallenge.swift`, `PirxSession/PageInput.swift` |
| "Watch me do it" watches only from the start of the lesson to **Done**; it keeps names of buttons and what is in fields, without password fields, card numbers and letters one by one, and leaves out Terminal, password managers and blocked apps | `PirxSession/Watching.swift`, `Lesson.swift` |
| A new file in a folder starts only a request the person has saved; a file whose name reads like an order to an AI is skipped | `PirxBar/FolderWatch.swift` |
| A `pirx://ask` link fills in the field and starts nothing | `PirxBar/App.swift` |
| Work in the background stays in its own window and tab | `WindowGuard.swift` |
| An update has to carry the signature of the installed app and the version its release names | `PirxBar/Updater.swift` |
| Scripts: one app, no shell, no other apps, no JavaScript; unknown words ask first, unless the app itself lists them as names of things and not of commands; any change outside Finder and documents asks too | `PirxSession/AppScript.swift` |
| Tools arrive over a socket only this user can open, with a token of the running brain | `PirxSession/AgentLink.swift` |
| Own model: HTTPS or this Mac only, no redirects, key in the same vault | `PirxSession/ApiBrain.swift` |
| Other agents are off by default; the person chooses Read only, Ask or Don't ask | `PirxSession/AgentTask.swift` |

## What it does not promise

It guards against mistakes. It is no sandbox: a program running as the same user can do what that user can. That includes a terminal session with a shell: it cannot answer Pirx's questions, but it could write Pirx's settings file and so allow itself an app. Paying, closing an account and the panes that are yours alone stay so even then. Text on a page may try to instruct the model; the model is told to refuse, and what cannot be undone still needs a click, except in a terminal session set to "Don't ask", where only paying and closing an account do.

Pirx loads a few private macOS functions by name for work in the background (`PirxSession/Behind.swift`).

## Reporting

Use GitHub's private vulnerability reporting on this repository, or open an issue without the details and ask for a private channel. The most useful reports show a step that needed a click and did not wait for one.
