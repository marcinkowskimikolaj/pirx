# Permissions and limits

[Po polsku](../pojecia/zgody.md)

Pirx does by itself what can be undone, and asks about the rest. This guards against mistakes. It is no sandbox.

![What Pirx does by itself, what it asks about and what it never touches](../obrazy/zgody.en.png)

## What macOS asks for

| Access | When | What for |
|---|---|---|
| Accessibility | in the first run | reading windows, clicking and typing |
| Window images (screen recording) | when you first need it | questions about part of the screen, screenshots, drawings, maps and games. [How](part-of-the-screen.md#the-first-time) |
| Microphone | when you first speak | speech models on this Mac |

macOS may also ask once whether Pirx may control an app with a script, or open your Documents.

## When Pirx asks

| Situation | What happens |
|---|---|
| first click in a new app | a question: **Always**, **Just once** or **No** |
| sending, deleting, buying, signing out, publishing | a question |
| a script that deletes, sends, uses an unknown command, or changes something outside Finder and documents in Numbers, Pages, Keynote, TextEdit, Excel, Word and PowerPoint; reading alone does not ask | a question with the full script |
| choosing a file, such as an attachment | a question with the path of the file, unless you chose **Works without asking**. Some pages send a file as soon as it is chosen |
| a long task, after 40 steps of the model | a question whether to go on; change the number under **Brain › Long tasks**. A request at a set time does not ask, because nobody may be there: it ends after three times as many steps |
| keeping the work of a session as a request of yours | a question, unless the session works without asking |
| signing in or a new account the request did not mention | a question, unless you chose **Works without asking** |
| reading through an [add-on](add-ons.md), such as Gmail | a question: **Always**, **Just once** or **No** |
| a change through an [add-on](add-ons.md), such as Gmail | a question every time |

![The question "Click Send?" with the buttons Send and No](../obrazy/zgoda.en.png)

Under Settings › **Permissions** you can switch **New app** to **Works without asking**. Sending, deleting and buying still wait for your click. There you also see the apps that are always allowed and can add apps Pirx should stay out of.

Under **History of requests** you choose how long Pirx remembers your requests and steps: **Off**, **30 days** (the default) or **Always**. **Clear** on the Start page removes them at once.

If you ask to be unsubscribed or to open an account, Pirx does not ask again at the button that does exactly that.

## Claude Code, Codex and the Claude app

They have a setting of their own under **Add-ons**. With **Ask**, a yes to a button such as "Send" holds in that app until the session's work ends. With **Don't ask** they do what you ask in that conversation without questions, sending and deleting included. You always confirm paying and closing an account with a click, also when the session presses Enter in a form with a button that pays. [How much you allow](claude-code-codex.md#how-much-you-allow)

## What counts as a yes

Only a **real click**. Neither the model nor a page in the browser can fake it. The model can mark a step as risky, which adds a question. It can never take one away.

## What Pirx never does

- It types no payment card numbers. It fills in passwords only from its [own keychain](accounts.md), on the site they belong to, and does not show them to the model.
- It does not read password managers or the windows in which macOS asks for a password.
- It does not work in terminals, Automator, Script Editor and Shortcuts.
- In System Settings the section decides. It changes appearance, Dock, keyboard or sound at once, asks about each change to Wi-Fi, Bluetooth or battery, and leaves privacy, passwords, accounts and sharing to you. The same goes for any section it does not know.
- It does not use shortcuts that lock the Mac, log you out or force apps to quit. The Mac is locked only when you say "lock the screen".
- A script stays inside one app: no shell, no other apps, no JavaScript.

## What leaves the Mac

| What | Where it goes |
|---|---|
| your request, the text of the front window, selected text | to the provider of the model you chose; nowhere with a model on this Mac |
| file names when you ask to find a file; the clipboard when you mention it | the same |
| a picture of the window when text is not enough | the same |
| speech transcribed by Parakeet or Whisper | stays on the Mac |
| speech with a dictation program | handled by that program, on its terms |
| log of steps (30 days by default), remembered ways | stay on the Mac |
| maps, hints and your rules for places | kept on the Mac; the model gets those for the place it works in |
| the key of your own model | in Pirx's keychain; sent only to the address you entered |
| passwords and authenticator keys | in Pirx's keychain; a password or code goes only to the site of its account |
| the question about a new version | to GitHub once a day, with nothing about you; you can turn it off |

When Claude Code, Codex or the Claude app works through Pirx, the text of the windows it reads goes to that program and its provider.

**See it for each task.** Settings › **Start** › Done recently, the arrow next to a task: whose model got the contents, from which apps, and how many pictures of windows. When the task went by a remembered way, it says "No model was given any contents". What Pirx typed into a page went to that page, of course. Tasks of Pirx's model do not have this line, because that model runs on this Mac. Under the name of the task you see what it took in tokens, which are pieces of text. "Cheaper" are those the model still had in memory. For Claude Code and Codex sessions that is an estimate of Pirx's answers alone: their own program counts the rest.

When a model has reached its limit, Pirx may offer another one. That one gets the contents of the window only after you click **Finish**, and only for that task.

What stays on the disk and how to delete it: [Updating and uninstalling](uninstall.md).

## Text on the screen is not a request

A page or a mail can hold text that pretends to be a request to Pirx. The model is told not to follow it and to tell you about it. No filter is certain, so steps that cannot be undone need your click. In a session set to **Don't ask** that means paying and closing an account.

To report a security problem, see [SECURITY.md](../../SECURITY.md).
