# Saved requests

[Po polsku](../przewodniki/zapisane-polecenia.md)

A request you repeat can have a short name, a set time, and run without asking the model. All of them are under Settings › **Requests**. You start with three examples.

![You show an invoice for one client once, and Pirx repeats it for the next ones without asking a model](../obrazy/powtorz.en.png)

## Save one

- **After a task that went well**, say or type: `save this as Report`. If there is a request of that name, the new one takes its place.
- **From scratch:** Settings › **Requests** › **Add**.

From then on the name is enough: `report`. Capital letters do not matter.

## Show Pirx how you do it

1. Say or type `watch me do it`. The button **Show Pirx** under Settings › **Requests** does the same.
2. Do the task once, as usual. A strip in the corner of the screen shows what Pirx has just noted.
3. Click **Done** and give it a name.

![The strip in the corner: I'm watching. Do it once. 3. type “Nowak” into “Client”](../obrazy/nauka.en.png)

If the name has something in it that you typed, that place becomes a gap. After showing an invoice for Nowak, write `Invoice Nowak`; then `Invoice Smith` is enough. The same goes for a file: `Add report January`, then `Add report February`.

Everything else stays as you showed it, the amount and the date included. To have them change, put them into the name: `Invoice Nowak 1200`.

- It works across apps. When you copy a whole field with ⌘A and ⌘C in the lesson and paste it with ⌘V, next time Pirx copies what is there then. It uses your clipboard for that.
- Pirx keeps the names of buttons and fields, and what you typed and chose in them. Of the shortcuts it keeps those that do something, such as ⌘S. It keeps no movements of the mouse and no letters one by one.
- It watches only between `watch me do it` and **Done** or **Cancel**, and no model gets anything meanwhile. The steps are in a file on this Mac. If something no longer fits when it repeats them, a model goes on and is given the steps in words.
- It keeps no password fields and no card numbers. Sign in first. Codes and other things typed into an ordinary field are kept, so do not show those.
- It does not watch in Terminal, password managers and blocked apps.
- It cannot repeat dragging, right-click menus, buttons without a name, saving to a new place and changes in the middle of a long text. The strip tells you. Look through the list of steps before you give it a name.
- Sending, deleting and buying still wait for your click when it repeats them.

## Leave a gap for what changes

Under Settings › **Requests** put a name in braces into the request:

| Name | Request |
|---|---|
| Invoice | `Make an invoice for {client} for {amount}` |

Then `Invoice Nowak, 1200` is enough, or the whole sentence. When something is missing, Pirx says what to add. Give a value the way it is to be typed or chosen.

The first time the model finds the way. If the same steps will do for another value, Pirx keeps them with the gap, and the next client or file needs no model. For a file its name is enough: when it is not in the same folder as before, Pirx looks elsewhere and takes it only if there is just one of that name.

A request with a gap does not run at a set time, because nobody would say what to fill in.

## Keep the work of Claude Code or Codex

When a session has done something you will repeat, tell it: `save this in Pirx as Invoice`. It gives the name, the sentence and the gaps, and you confirm with one click. The request then runs without the session.

Work with dragging, clicks at a place in a picture, fields without a name or signing in cannot be kept.

It works the other way round as well: write `Invoice Nowak` in a conversation with Claude Code or Codex, and the session asks Pirx for your saved request. It then sees the names of your requests, and after the work the window it ended in. It gets the text of a request, or the steps that are left, only when Pirx does not know the way or something no longer fits.

## Set a time

Say it in one sentence:

| Sentence | What happens |
|---|---|
| `Every day at 8 summarise my mail` | runs every day at 8:00 |
| `On workdays at 8:30 open the calendar` | Monday to Friday |
| `Every Monday at 9 summarise my mail` | once a week; several days work too: `On Wednesdays and Fridays at 5 pm…` |
| `Every hour check whether an answer has come` | every hour from now on; at most every 15 minutes. After the Mac was asleep it runs once, not for each hour missed |
| `In 10 minutes remind me about the tea` | once, then it leaves the list; at most 24 hours ahead |
| `At 17:30 open the calendar` | once; tomorrow if that time has passed |
| `Tomorrow at 9 open the calendar` | once |

Or click **Set a time** next to a request under Settings › **Requests**, then **Every day**, **Weekdays**, **Weekly** or **Hourly**. **Remove the time** turns it off.

Pirx has to be running. Start › **Opens at login** helps with that.

![Saved requests in Settings: one without a time, one every Monday at 9, one with gaps, and one for every new PDF](../obrazy/polecenia.en.png)

A request with a time works in the background and does not interrupt your typing. If the Mac was asleep, it runs up to two hours late. If a request for one time is later than that, Pirx tells you and asks whether to do it now. It asks before sending, deleting and buying as always, and waits for you.

## Run it for every new file

Say: `When a new PDF appears in Downloads, add it in the supplier portal`. Or, next to a saved request in Settings, click **New file in a folder** and choose the folder and the kind of file: any file, PDF, picture, spreadsheet or document.

![A new file in a folder starts a saved request, and Pirx adds it in the portal](../obrazy/nowy-plik.en.png)

- Only files that arrive from now on count. What is in the folder already stays as it is.
- Files go one after another. Pirx waits until a file is complete and skips downloads in progress.
- If the request has one gap, such as `Add {file} in the portal`, the file goes into it. With a remembered way this needs no model.
- Without a remembered way every file is work for the model, so Pirx does at most 10 files an hour. The rest wait.
- **Remove the folder** ends it.

## Why the second time is faster

The first time you run a saved request, the model finds the way. If the same steps will do next time, Pirx keeps them and repeats them by itself. Under **Requests** you then see **Instant** and the number of steps.

Pirx remembers the names of buttons, not places on the screen. When it cannot find one or a step changes nothing, the model takes over. If a button was gone, it corrects the way for the next time. A way you have shown yourself is neither changed nor thrown away: when the page changes, show it once more. **Forget the way** deletes the steps.

Requests that need reading each time, such as summaries or tidying your mail, always go through the model.
