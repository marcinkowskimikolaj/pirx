# First five minutes

[Po polsku](../start.md)

By the end of this page Pirx will have done its first task on your Mac.

**You need** a Mac with Apple silicon and macOS 15 or later, and one model: [Claude Code](https://code.claude.com/docs/en/setup) or [Codex](https://developers.openai.com/codex/cli), signed in, or [your own](own-model.md).

1. [Download the DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest) and drag Pirx onto the Applications folder.
2. Open Pirx. macOS says it cannot check the developer. Click **Done**.
3. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway** next to Pirx.
4. The first run opens. It has five steps and shows at each one whether it works yet:

   | Step | What you do |
   |---|---|
   | Mac access | turn Pirx on in the Accessibility list; the step ticks itself |
   | Model | choose who does the thinking; Pirx sends it a test question |
   | Voice | choose a dictation app or a model, or skip it |
   | When it asks | choose whether it asks before each new app |
   | First task | press ⌥ Space and type what to do |

## What next

- Ask for something that takes clicking: "fill in this form with my details", "find the cheapest ticket for Saturday".
- Press ⌥ Space again while it works to add something. **Esc** stops it.
- Under **Start**, **You can also say** has ready examples: a request at a set time, keeping watch, a second task beside the first, and saving a request under a name.
- Tell Pirx about yourself under **About you**, and how you want things done in a given app under [Places](places.md).
- Do you use Claude Code or Codex? [Connect Pirx to them](claude-code-codex.md).

## Language

Pirx speaks the language of your Mac: Polish if it is Polish, English otherwise. To change it, go to **About Pirx › Language** and click **Restart**. You can give requests in any language your model knows.

## Updates

Pirx asks GitHub for a new version once a day. When there is one, you see it under **About Pirx**: **Download**, then **Install and restart**. The new version must carry the same signature as yours, and your permissions and settings are kept. You can turn the check off.

> **Privacy.** Your request and the text of the front window go to the provider of your model, unless the model runs on this Mac. Details: [SECURITY.md](../../SECURITY.md).
