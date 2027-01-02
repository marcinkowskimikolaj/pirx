# What's new

[Po polsku](CHANGELOG.md)

## 1.2.1 (2 January 2027)

- **A payment asks also when the browser is in front.** With the browser in front before Pirx opened a page in it, Enter or space on "Place order" could go through without a question. The browser named its address bar as the place of the cursor, while the keys went to the page. Now Pirx checks on the page itself, and where the page is too long to check in time, it asks. Thanks to u/apptierlist for the tip.

## 1.2.0 (30 December 2026)

**New**
- **Saved requests with a gap.** You save "Make an invoice for {client}" once and then say "Invoice Nowak". Once the way is remembered, the next client or file needs no model.
- **The work of Claude Code and Codex as a request of yours.** Ask the session to save what it did. The request joins your list and runs without the session.
- **More times:** "every Monday at 9", "on Wednesdays and Fridays at 5 pm", "every hour", "every 30 minutes", in Polish too, and in Settings.
- **"Watch me do it".** You do something once, and Pirx keeps the steps and repeats them for the next client or file. No model takes part.
- **Claude Code and Codex do your saved requests.** Say "Invoice Nowak" in the conversation, and the session hands it to Pirx in one call, because Pirx knows the way. New MCP tool: `saved`.
- **"Show me first".** Pirx only looks around and gives you a plan. It begins when you click **Do it**.
- **A new file in a folder starts a request.** "When a new PDF appears in Downloads, add it in the supplier portal". You can also choose the folder next to a saved request.
- **"Show numbers".** Every button in the window gets a number, and you say "seven". It works for icons without a name, without the mouse and without a model.
- **A demo without an account.** In the first step and under About Pirx, **Show me** opens a trial file, adds three lines and saves it. No model takes part.
- **Work under a film.** While you watch a film on the whole screen, Pirx works behind it, and the film stays in front.
- **Removing Pirx with one button.** About Pirx › **Remove…** says what will be lost, and only after your click removes the app, its data and the macOS permissions.
- **A link that fills in the field.** `pirx://ask?text=…` in a note or a shortcut puts a request into the field. You send it yourself.
- **Date and time in one step** in web forms and in apps.
- **What left the Mac and to whom, for every task.** Open it under Start › Done recently: whose model got the contents, from which apps, and how many pictures of windows. For a remembered way it says "No model was given any contents".
- **What every task took**, in tokens, under Start › Done recently.
- **After 40 steps Pirx asks whether to go on.** Change the number under Brain › Long tasks, or turn the question off.
- **When a model has reached its limit, another one can finish the task.** Pirx only offers it, because the contents of the window then go to another company.

**More reliable**
- **A Claude Code or Codex session has one browser window of its own** for all its pages. It closes when the session is done, and your tabs and windows stay as they are. The session clicks, types and scrolls there even while you are in another window of the same browser.
- **On pages it clicks and types as one does at a keyboard.** The click lands on the button with the mouse of that page, and text goes in letter by letter, so suggestions, codes with a box per digit and fields with a format work. Between pages of one site Pirx keeps a calm pace.
- **The "I am not a robot" test is left to you.** Pirx recognises it, stops and says where it waits for you. When a site asks to slow down, it has the model stop.
- **Lists that a page draws itself** take a choice like ordinary ones. A button hidden in a scrolling panel is brought into view first.
- **Work in the background is calmer.** Further pages in Chrome, and the same lists of choices on them, no longer bring it to the front while you type elsewhere.
- **Quick steps in a row land right even while the page moves.** Pirx waits until it has come to rest.
- **Requests at a set time and remembered ways keep their page awake** when other windows cover it.
- **The first page of a session no longer waits for the browser to describe it anew.**
- **The same on many pages in one call.** `steps` can now open pages and choose a file, and `scroll` goes down a long list until the text you want shows.
- **A site that asks for notifications or your location no longer hides its page from Pirx.** It works on and leaves the answer to you.
- **Several things in one look:** `look` with `find: "price | delivery"` looks for both and says which is not there. Words of the address and the tabs are given apart, because the page does not say them.
- **A heading such as "How to pay" is no payment**, so Pirx does not ask about it.
- **A question about cookies no longer swallows clicks in silence.** When it lies over a text that is to be clicked, Pirx says what is in the way. Lists made of plain texts are now chosen from in one step.
- **Two sessions at once in one browser** wait for each other at every step, so the letters of one never land in the page of the other.
- **A remembered way mends itself.** When a page changes a button, the model finishes the task and corrects the way for the next time. One slip does not delete it, and what you have shown it yourself Pirx neither changes nor throws away.
- **Buttons further down a page are there at once**, without scrolling, and opening a page gives its contents right away. Work on many similar pages, such as changing the prices of your ads, takes clearly fewer steps.
- **A long text arrives whole and in the right order.** When the editor of a page moves the cursor back or loses words, Pirx notices and types the text again, piece by piece.
- A page always hears of the text typed into it, in an empty editor too.
- **An attachment goes in while you work in another app.** When the file window does not take it the first time, Pirx tries again.
- **Pirx reads more of a page:** prices after a discount and ratings that stand only in the name of a group, and buttons in deeply nested comments. When a word it looks for is not in the text, it checks the picture of the window.
- **"Done" means done.** When the window looks the same after a step, Pirx says so. Long work is checked before it ends.
- **Claude Code and Codex use less:** the descriptions of the tools and what comes back after a step are shorter. `look` still gives the whole window.
- When a form has no field of the name you asked for ("shipping city"), Pirx asks instead of filling in a similar one ("Billing City").
- An accidental click during work in the background no longer stops it for good.
- **Fewer needless questions.** A script that only reads from an app, such as Mail or Music, does not ask. Neither does closing the window of a document, because macOS itself asks about unsaved changes. Deleting, sending and changes in Mail, Notes or Calendar ask.
- **A saved request goes through several apps and one file after another by itself**, for example: add a line to a document in TextEdit, save it and add it in a portal.
- With "works without asking", moving a slider or selecting text no longer sends you to the questions about permission.
- An app whose process macOS has lost track of gives a clear message. Before, Pirx could read the window in front instead.

**Security**
- The buttons of a macOS permission window ("Allow") no longer appear among the buttons of an app read in the background, and clicking them is blocked.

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
