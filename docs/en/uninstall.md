# Updating and uninstalling

[Po polsku](../przewodniki/odinstalowanie.md)

## Update

- **In the app.** Once a day Pirx asks GitHub for a new version. When there is one: **About Pirx › Download**, then **Install and restart**. Pirx accepts only a version with the same signature and moves the old one to the Trash. The switch **Checks once a day** turns this off.
- **In Terminal.** The command that installs Pirx also replaces it with the latest version:

```sh
curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
```

macOS permissions, accounts, saved requests and settings stay. A Claude Code or Codex session that is using Pirx right then has that work cut off, so update when nothing is running.

## Remove it with one button

Settings › **About Pirx** › Removing Pirx › **Remove…**. Pirx first says what will be lost, including how many passwords are under Accounts. Only when you click **Remove everything** does it disconnect Claude Code, Codex and the Claude app, delete the data, settings and macOS permissions, and move the app to the Trash. This cannot be undone.

Below is the same step by step, if you would rather do it by hand or keep the data.

## Before you remove Pirx

- **Move your passwords.** The accounts under **Accounts** are in an encrypted file of Pirx. Once the data is deleted they cannot be recovered. Copy the passwords you need, or move the accounts to Apple's keychain: [Accounts and passwords](accounts.md).
- **Disconnect your AI.** Add-ons › Claude Code and Codex › **Disconnect** next to each program. Otherwise Claude Code, Codex and the Claude app look for Pirx at every start.
- **Turn off opening at login.** Start › **Opens at login**.

## Remove the app

Click the Pirx icon in the menu bar, choose **Quit**, and move `Pirx.app` from Applications to the Trash.

## Remove the data

Throwing the app away leaves on the disk:

| Where | What |
|---|---|
| `~/Library/Application Support/Pirx/` | the log of steps, remembered ways, maps and rules for places, speech models, Pirx's model (3.2 GB), and `sejf.pirx` with the accounts and passwords |
| the settings `pl.simplify.pirx` and `pl.simplify.pirx.goscie` | your choices, saved requests, the About You note, permissions for apps |
| the keychain item `pl.simplify.pirx.sejf` | the key to the file `sejf.pirx` |
| `~/Library/Caches/Pirx` | a list of the apps on this Mac, so that they need not be looked for each time |
| `~/Library/Caches/pl.simplify.pirx`, `~/Library/HTTPStorages/pl.simplify.pirx` | the cache of the question about a new version, if there is one |

This deletes all of it, **passwords included, and cannot be undone**:

```sh
rm -rf ~/Library/Application\ Support/Pirx ~/Library/Caches/Pirx ~/Library/Caches/pl.simplify.pirx ~/Library/HTTPStorages/pl.simplify.pirx
defaults delete pl.simplify.pirx
defaults delete pl.simplify.pirx.goscie
security delete-generic-password -s pl.simplify.pirx.sejf
```

A message that something was not found only means that Pirx never made it.

The entries in the permission lists of macOS stay. In System Settings › Privacy & Security › **Accessibility**, and also **Screen Recording** and **Microphone**, select Pirx and click the minus.

Pirx installs neither the models of Ollama and LM Studio nor Claude Code and Codex, so there is no reason to remove those with it.
