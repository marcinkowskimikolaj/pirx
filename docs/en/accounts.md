# Accounts and passwords

[Po polsku](../przewodniki/konta.md)

Pirx signs in for you, opens accounts and fills in codes. Passwords are kept in Pirx's own encrypted keychain, and Pirx types them itself. The model is only told that the field is filled in.

## Add an account

1. Settings › **Accounts** › **Add account**. Once there are accounts, the button says **Add**.
2. Enter the site (for example `github.com`), the login and the password. **Generate** makes a strong one of 20 characters; once saved, you can copy it from the list with **Copy password**. The clipboard forgets it after a minute.
3. Does the site use an authenticator app? Paste the secret it shows next to the QR code into **Authenticator key**. Pirx works out the codes itself.

The switch next to an account sets whether the agent may sign in with it. After that, "sign me in to GitHub" is enough. It works from [Claude Code, Codex and the Claude app](claude-code-codex.md) too.

## Two keychains

| | Pirx's keychain | Apple's keychain |
|---|---|---|
| What is in it | the agent's accounts, its mailbox, the key of your own model | your passwords and one entry, "Sejf Pirxa", the key to Pirx's keychain |
| Who uses it | only Pirx | you and macOS |

The agent opens accounts on its side and does not clutter your passwords. To take one over, click **Change** next to it and then **Move to Apple's keychain**. You will find it in Keychain Access.

The file is `~/Library/Application Support/Pirx/sejf.pirx`, and it opens only on this Mac.

## Key for your own model

The bottom of the page shows whether a key is saved. **Add** or **Change** takes you to Brain, where you paste it. [Your own model](own-model.md)

## Connect a mailbox

Codes and links arrive there when the agent opens an account or signs in. Best use a separate one, not your personal mailbox.

| Mailbox | What to do |
|---|---|
| Gmail in the browser | Enter the address. Sign in to it once in your browser, or enter the password too and Pirx signs in by itself. It opens the mailbox in a tab of its own, takes the code and closes the tab. |
| Other, over IMAP | Enter the address and password. Gmail, iCloud and Yahoo need an app password from your account settings. |

## Ask for a new account

"Open an account for me on shop.com". Pirx generates a password, saves it first and only then types it into the form. Terms of service and "I am not a robot" tests are left to you.

## What it watches over

- A password goes only to the site the account belongs to, and only over HTTPS. The one exception is a page on this Mac, such as `localhost` while you build it.
- Before the model sees the text of a window, everything kept in the vault is cut out. A picture of a page that shows a password is withheld.
- Pirx does not paste a password from the clipboard, and removes one the agent has copied.
- It takes a code only from a mail of the site that asks for it, no older than 15 minutes.

## What it does not promise

The site you sign in to gets the password; that is what signing in means. A program running under your account can ask macOS for the key to Pirx's keychain, and macOS then asks you.
