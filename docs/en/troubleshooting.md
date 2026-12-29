# Troubleshooting

[Po polsku](../problemy.md)

The most common first. Messages from the screen are in bold.

## macOS does not let me open Pirx

Pirx has no paid Apple certificate. Try to open it, then go to System Settings › Privacy & Security, scroll down and click **Open Anyway**. The button is there for an hour after you tried.

## Pirx sees nothing or does not click

Turn Pirx off and on again in System Settings › Privacy & Security › Accessibility. If you build it from source with another signature, macOS takes it for a new app and needs your permission again.

## **Pirx has to see the screen for this**

Drag Pirx's icon into the list that has opened, then try again. If you closed it: Settings › **Permissions** › **Window images** › **Turn on**. Still nothing? Click **Restart** there. [More](part-of-the-screen.md#the-first-time)

## **Claude is not signed in** or **Codex is not signed in**

Open Terminal, type `claude` or `codex login` and sign in. Then Settings › **Brain** › **Check**.

## The Claude limit is used up

The limit belongs to your subscription. When you have another model too, Pirx offers **Finish**: that model gets the request, the steps already done and what the window says, for this task only. Pirx never switches by itself. Or wait until the limit renews, or choose another model under **Brain**.

## **Needs macOS 27**

Pirx's model runs only on macOS 27. On an older system use Claude, Codex or [your own model](own-model.md).

## **The model on this Mac is not responding**

This is about your own model. Start Ollama or LM Studio. For Ollama you can check with `curl http://localhost:11434/v1/models`.

## My own model answers but clicks nothing

It does not support tool calling. Choose a model that does.

## Claude Code, Codex or the Claude app does not see Pirx

Start a new session, or quit the Claude app and open it again. Then check **How much you allow** under Settings › **Add-ons**. [More](claude-code-codex.md#when-something-does-not-work)

## **Another app uses the shortcut**

Choose another one: Settings › **Start** › **Shortcuts**.

## It reads the text of a page but does not see the buttons

Browsers based on Chromium turn on Accessibility only when an app asks for it. Pirx does that by itself, but the first reading can be incomplete. Repeat the request.

## It does not type in the background

Some apps take keys only when they are in front. Pirx tells you that the text did not arrive. Give the request without "in the background".

## It did the step but says that nothing has changed

The app did not report the change. Look at the window and tell Pirx in the field what you see.

## See what is going on

Start Pirx from Terminal to see the time of each step. Quit the running copy first.

```sh
PIRX_TRACE=1 /Applications/Pirx.app/Contents/MacOS/Pirx --zdarzenia
```

The output holds the text of your windows. Read it before you send it to anyone.

Still stuck? [Open an issue](https://github.com/marcinkowskimikolaj/pirx/issues).
