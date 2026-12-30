# First five minutes

[Po polsku](../start.md)

By the end of this page Pirx will have done its first task on your Mac.

**You need** a Mac with Apple silicon and macOS 15 or later, and one model: [Claude Code](https://code.claude.com/docs/en/setup) or [Codex](https://developers.openai.com/codex/cli), signed in, [Pirx's model on this Mac](own-model.md) (macOS 27), or [your own](own-model.md#your-own-model).

## Install

Paste this into Terminal. It checks the download, puts Pirx into Applications and opens it:

```sh
curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
```

**Without Terminal:**

1. [Download the DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest) and drag Pirx onto the Applications folder.
2. Open Pirx. macOS says it cannot check the developer. Click **Done**.
3. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway** next to Pirx.

## The first run

Pirx opens with five steps and shows at each one whether it works yet:

| Step | What you do |
|---|---|
| Mac access | click **Turn on**, then turn on the switch next to Pirx in System Settings; the step ticks itself |
| Model | choose who does the thinking; Pirx sends it a test question |
| Voice | choose a dictation app or a model, or skip it |
| When it asks | choose whether it asks before each new app |
| First task | press ⌥ Space and type what to do; here you can also connect Claude Code, Codex and the Claude app |

Would you like to see it first? Once access is on, click **Show me** in the first step. Pirx opens a trial file in TextEdit, adds three lines and saves. It needs no account and no model for that. Only with Pirx's own model chosen the demo does not run.

Accessibility is the only permission Pirx needs to start. If you try your voice, macOS also asks about the microphone. Pirx asks to see the screen when you first need it, for example to [ask about part of the screen](part-of-the-screen.md#the-first-time).

To open Settings later, click Pirx in the menu bar and choose **Settings…**. To go through the first run again: **About Pirx** › First run › **Start**.

## What next

- Do you use Claude Code, Codex or the Claude app? [Connect them](claude-code-codex.md), and they can work your Mac in the middle of a conversation.
- Ask for something that takes clicking: "fill in this form with my details", "find the cheapest ticket for Saturday".
- Press ⌥ Space again while it works to add something. **Esc** stops it; while it works [in the background](background.md), press it twice.
- Under **Start**, **You can also say** has ready examples: a request at a set time, [keeping watch](keeping-watch.md), a second task beside the first, and saving a request under a name.
- Tell Pirx about yourself under **About you**, and how you want things done in a given app under [Places](places.md).

## Language

Pirx speaks the language of your Mac: Polish if it is Polish, English otherwise. To change it, go to **About Pirx › Language** and click **Restart**. You can give requests in any language your model knows.

## Updates

Pirx asks GitHub for a new version once a day. When there is one, you see it under **About Pirx**: **Download**, then **Install and restart**. The new version must carry the same signature as yours, and your permissions and settings are kept. You can turn the check off.

> **Privacy.** Your request and the text of the front window go to the provider of your model, unless the model runs on this Mac. Details: [Permissions and limits](permissions.md).

Does something not work? [Troubleshooting](troubleshooting.md). All pages: [Pirx guides](README.md).
