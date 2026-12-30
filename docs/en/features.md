# All features

[Po polsku](../funkcje.md)

What Pirx does, how to use it and what happens then. The examples in quotes are what you type or say in Pirx's field (⌥ Space). The paths lead through the **Settings…** window from Pirx's icon in the menu bar.

**Jump to:** [Clicking and typing](#clicking-and-typing) · [Work in the background](#work-in-the-background) · [Claude Code, Codex and other AI](#claude-code-codex-and-other-ai-over-mcp) · [Models](#models) · [Accounts and passwords](#accounts-and-passwords) · [Voice](#voice) · [Places and learning](#places-and-learning) · [Requests, times, watching](#requests-times-watching) · [Showing and part of the screen](#showing-and-part-of-the-screen) · [Permissions and safety](#permissions-and-safety) · [Updates, language, look](#updates-language-look)

Most features need Claude, Codex or your own model. **Pirx's model** on this Mac does simple requests in the front window: click, type, scroll, find.

## Clicking and typing

Guides: [First five minutes](start.md), [Everyday things](everyday.md), [From request to click](how-it-works.md), [List of requests](reference.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Request field.** Takes a request in any app. | press ⌥ Space briefly | The shortcut works everywhere, and the front app does not get the space. After you send, the keyboard goes back to it. |
| **Clicking and filling in.** Clicks, types, chooses from lists, moves sliders, walks through menus. | "Fill in this form with my details" | Pirx reads the window as text and numbers the buttons and fields. The model names the numbers, often several steps at once, and after each it hears what has changed. |
| **Lists.** Does the same with many mails, files or tasks. | "Archive the offers in this mailbox" | It also reads rows out of view. After an action it checks what has gone and how many are selected. |
| **The plan first.** It says what it will do before it begins. | "Show me first: tidy up my Downloads", then **Do it** | The model can only look then. Pirx refuses every step that changes something until you agree. |
| **Click by number.** Every button in the window gets a number. | "show numbers", then "7" or "click seven" | No model and no mouse. It also works for icons that have no name. |
| **A link to a request.** Fills in the field from a note, a bookmark or Apple's Shortcuts. | `pirx://ask?text=Summarise%20my%20mail` | The link only puts the text in. You send it yourself. |
| **Selected text.** Fixes, translates or shortens what is selected. | select text, then "fix" | The selection goes to the model with the request. In a writing field the new version replaces the old one, on a web page the result is in the answer. |
| **The thing under the mouse.** Understands what "this" means. | point with the mouse and ask "what is this?" | Pirx checks which element is under the pointer and gives the model its name. |
| **Many changes with one script.** Changes cells, files or events without clicking one by one. | "Make an Archive folder here and move files a and b into it" | The model writes AppleScript for one app. Only known, harmless words pass without a question; the rest, and any change outside Finder and documents, Pirx shows you to approve. |
| **Work on pages as at a keyboard.** | happens by itself | The click lands on the button, text goes in letter by letter, and pages of one site open at a calm pace. The "I am not a robot" test is left to you. [More](how-it-works.md#on-web-pages) |
| **Drawings, maps, games.** Clicks where there is no text. | "Click the green square" | Pirx takes a picture of the window, reads the words in it on this Mac and clicks the chosen point. It needs the access **Window images (Screen & System Audio Recording)**. |
| **Dragging and drawing.** Drops one thing on another and draws lines. | "Move the Offer card to the Done column" | Pirx holds the mouse button and moves the pointer. It draws and moves maps in the background too, but moves things only in the front app. |
| **Instant requests.** Tabs, windows, scrolling, zooming, copying, keys. | "new tab", "scroll down", "press cmd+t" | Pirx knows the sentence from a list and acts without asking the model. |
| **Volume and window layout.** | "volume 30", "window left" | Without the model: Pirx sets the sound in macOS and moves the front window. |
| **Music.** Pause, next, previous. | "next song" | Pirx presses the media key, so it controls whatever is playing. |
| **Screenshot and screen lock.** | "take a screenshot", "lock the screen" | The picture lands on the Desktop. Locking is the system shortcut ⌃⌘Q. |
| **Clipboard.** Takes text from it and puts the result there. | "Translate what is on my clipboard", "Summarise this page and copy it to the clipboard" | Pirx reads the clipboard only when the request mentions it. It skips what a password manager has marked as secret. |
| **Files by name.** Finds and opens a document. | "Find and open the rental agreement" | It searches Spotlight, your home folders and the cloud. It does not open programs, scripts or installers. |
| **Attachments and saving.** Picks a file in the window for choosing one and saves under the name you give, in the background too. | "Attach the rental agreement to this mail", "Save this as Report in Documents" | macOS draws such a window in a separate program. Pirx types the path there and presses the button, and the app stays underneath. It does not pick hidden files or the settings of programs. |
| **Adding while it works.** Changes or completes the request under way. | ⌥ Space while it works, or **Add more** | The steps wait until you finish typing, and those planned earlier are dropped. |
| **Stop and resume.** | Esc or **Stop**; after you take over the mouse, **Resume** | Pirx tells your movements from its own. When you move the mouse or start typing in the app it works in, it pauses. |
| **Undo the last step.** | **Undo** next to the answer | It appears after typing text, closing a tab and moving to the Trash. Pirx uses that app's undo shortcut. |
| **Earlier requests with the arrow.** | arrow up in the field | The field remembers requests since Pirx started. |
| **Done recently.** A list of your requests and the work of Claude Code and Codex, with the result, the time and the tokens used. | **Start › Done recently**; the arrow shows the steps, a click on a request puts it in the field | The log of steps is a file on this Mac, kept 30 days. **Clear** removes it at once, and **Permissions › History of requests** sets how long it stays and whether it is made at all. |
| **Conversation.** The next request can refer to the one before. | type a reply under the result; to start over: menu bar icon › **New conversation** | The model remembers earlier requests. After a 15 minute break it starts fresh. |

## Work in the background

Guides: [Work in the background](background.md), [Several tasks at once](several-tasks.md)

| Feature | How to use it | How it works |
|---|---|---|
| **In the background from the start.** Pirx clicks in one app, and the front and the pointer stay yours. | "In the background, in Safari: find the three cheapest flights to Rome" | Clicks and keys go straight to that program, without the mouse and the front window. |
| **Leaving while it works.** It finishes underneath when you go elsewhere. | click another app; the switch **Start › Keeps working in the background**; to stop: Esc twice | Pirx notices that you changed apps and sends the next steps to the previous one. |
| **Its own window and tab.** It leaves alone the windows you have open in the same browser. | happens by itself | Pirx remembers the window and tab of its work. When you switch to another tab, it opens its page in a separate window. |
| **Under a film on the whole screen.** The film stays in front. | happens by itself | Pirx reads, clicks and fills in ordinary fields behind it. Editors of pages, and pages that load more as they scroll, wait until you are back at your windows. |
| **Several tasks at once.** A second and third task beside the main one. | "Separately: find a hotel in Rome" | Each task is run by a separate copy of Pirx with its own bar in the corner of the screen. |

## Claude Code, Codex and other AI over MCP

Guides: [Your AI works your Mac](claude-code-codex.md), [Add-ons](add-ons.md), [instructions for the AI itself](../dla-ai.md)

MCP is the way AI programs use the tools of other programs.

| Feature | How to use it | How it works |
|---|---|---|
| **A chat with AI clicks on your Mac.** The session reads windows, clicks and types while you talk to it. | in Claude Code: "move my Dock to the left" | The session gives the steps itself, and Pirx does them in the background and sends back what has changed. If Pirx is not running, it starts by itself. |
| **The AI connects itself.** | **Add-ons › Claude Code and Codex › Copy for your AI**, then paste the text to your AI | The text points to a file with instructions that is inside the app. The AI adds Pirx on its side and checks the connection. |
| **Connect with a button.** Claude Code, Codex and the Claude app for Mac. | **Add-ons › Claude Code and Codex › Connect** | Pirx adds itself to that program's settings and leaves the rest unchanged. **Disconnect** removes it. |
| **Other programs with MCP.** | add the command `/Applications/Pirx.app/Contents/MacOS/Pirx --mcp` in them | It is an ordinary local MCP server. |
| **How much you allow them.** Off, Read only, Ask, Don't ask. | **Add-ons › Claude Code and Codex › How much you allow** | A change ends the work of sessions that are running. Payment and closing an account wait for a click in every mode. |
| **Two sessions at once.** | start a second session in another terminal window | Each gets its own copy of Pirx. After 10 minutes of silence the copy closes. |
| **Session bar.** You see who is working and what it does. | **Add more** or **Stop** in the bar in the corner of the screen | What you add reaches the session with the next answer. After a stop it should ask you what next. |
| **System Settings.** A session changes the settings of the Mac. | "turn off the animation when apps open" | In **Ask** mode the section decides: appearance and devices at once, network and battery after a click. Privacy and passwords only you change, in every mode. |
| **Handing a step to you.** | happens by itself when the step is yours | The session opens the right place in front and waits for your word. |
| **Connectors from your Claude account.** Pirx uses services connected on claude.ai, for example Gmail. | **Add-ons › Connectors from your Claude account › Load list**, turn on the ones you want | Works when Claude does the thinking. Reading can be allowed for good, Pirx asks about every change. |
| **Your own MCP servers.** Extra tools for Pirx. | **Add-ons › Your own MCP servers › Add** | You give an `https://` address or a command. Works when Claude does the thinking. |

## Models

Guide: [A model on this Mac and your own model](own-model.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Claude.** | **Brain › Who does the thinking › Claude › Use** | Pirx asks through Claude Code signed in to your account, within your limit. |
| **Codex.** GPT models. | **Brain › Who does the thinking › Codex › Use** | The same, through Codex. |
| **Pirx's model.** Simple requests without an account and without the internet. | **Brain › Who does the thinking › Pirx's model › 3.2 GB** | Gemma 4 E2B from Kamil Pyć runs on this Mac, so the request and the text of the window do not leave it. It needs macOS 27. |
| **Ollama and LM Studio.** Another model on this Mac. | **Brain › Your own model › Set up › Ollama** | Pirx loads the list of models from the program and gives the model the same tools as the others. The model has to be able to use tools. |
| **OpenRouter and other APIs.** | **Brain › Your own model › Set up › OpenRouter** or **Other**, then the key | The address has to be compatible with the OpenAI API and start with `https://`. The key is kept in Pirx's keychain. |
| **Test question.** Says whether the model answers and after how many seconds. | **Brain › Check** | Pirx asks one short question. |
| **Variant and internet.** A faster or stronger variant, searching the web, the fast mode of Codex. | **Brain › Model**, **Searches the internet**, **Fast mode** | A change works from the next request. |
| **A question on a long task.** After 40 steps Pirx asks whether to go on. | **Brain › Long tasks**: 20, 40, 100 or never | Each step is a question to the model. Without your yes the model says what it has done and what is left. A request at a set time does not ask but ends after three times as many steps. |
| **A second model after the limit.** Finishes the task when the first one has run out of its limit. | **Finish** under the message about the limit | The second model gets the request, the steps done and the text of the window. The next request goes back to the chosen model. |
| **Silence of the model.** The field says "No internet, waiting" or "The model is taking longer than usual". | happens by itself | When the model is silent, Pirx checks the network connection. |

## Accounts and passwords

Guide: [Accounts and passwords](accounts.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Pirx's keychain.** A separate place for the agent's accounts. | **Accounts** | An encrypted file on this Mac. Its key is one entry in the macOS keychain. |
| **Adding an account.** | **Accounts › Add account**; a switch says whether the agent may use it | The model sees the name, the site and the login, never the password. |
| **Password generator.** | **Generate** next to the Password field | 20 characters: small and capital letters, digits, symbols, without letters that are easy to confuse. |
| **Signing in.** | "Sign me in to GitHub" | Pirx checks the address of the page and types the login and password itself. On another page it refuses. |
| **New account.** | "Open an account for me at shop.com" | Pirx makes a password, saves it first and then types it into the form. The terms and the "I am not a robot" test are left to you. |
| **2FA codes.** | paste the secret into **Authenticator key** at the account | Pirx works out the code like an authenticator app and types it into the field. |
| **A code from a mail in the browser.** | **Accounts › The agent's mailbox › Connect › Gmail in the browser** | Pirx opens the mailbox in a separate tab, takes the fresh code from that site, closes the tab and types the code. |
| **Signing in to the mailbox.** | give the password when you connect Gmail | The password goes into Pirx's keychain as an account. The agent uses it when nobody is signed in. |
| **A mailbox over IMAP.** Codes, links and reading the agent's mail. | **Accounts › The agent's mailbox › Connect › Other, over IMAP** | Pirx reads the mail straight from the server, from the last 7 days. It cuts out codes and the ends of links before the model sees them. |
| **Moving to Apple.** | at the account, **Change › Move to Apple's keychain** | The entry goes to the macOS keychain and leaves Pirx's keychain. An account with 2FA codes stays in both. |
| **Copying a password.** | **Copy password** at the account | After a minute Pirx clears the clipboard, if nothing else has gone into it. |
| **Hiding passwords.** | happens by itself | Before the text of a window goes to the model, Pirx replaces passwords and codes in it with dots. It holds back a picture of a page that shows a password. |

## Voice

Guide: [Voice](voice.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Speech instead of typing.** | hold ⌥ Space, speak, let go | Pirx records while you hold the shortcut and turns the speech into a request. |
| **Speech models on this Mac.** Parakeet v3, Whisper large-v3 turbo, Whisper small. | **Voice › Models on this Mac**, the button with the size, then **Use** | The recording is transcribed on the Mac, without the internet and without an account. |
| **A dictation app.** For example Wispr Flow. | **Voice › Dictation apps › Use** or **Add** | Pirx opens the field and starts the app, and the app types the text into it. |
| **Microphone test.** | **Voice › Try it › Speak** | Shows what the chosen model heard. |
| **Reading answers.** | **Voice › Reads answers aloud** | A macOS voice reads. Pirx picks the best one installed in the language of the answer. |
| **Listening after a question.** | **Voice › Listens after its own question** | When Pirx asks you something, it turns on the microphone itself and stops when it goes quiet. |
| **Checking before sending.** | turn off **Voice › Starts at once** | The text waits in the field for Enter. |
| **Words heard wrong.** Fixes names that dictation gets wrong. | **Voice › Words heard wrong**, for example `clod = Claude` | Pirx replaces whole words in the request before it goes to the model. Up to 50 lines. |

## Places and learning

Guide: [Places](places.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Your rules.** What to do your way in a given app or site. | **Places › Your rules › Add** | Pirx adds the rule to the request when it works in that place. |
| **A map of a place.** Where search, selecting and the main buttons are. | **Places › Maps › Look around**, then **Keep** | Pirx looks around for about 30 seconds. The code then allows only steps that change nothing. |
| **An offer in a new place.** | **Places › Offer this in new places** | A question appears under the field, at most twice for one place. |
| **What it has learned.** A shorter way after a harder task. | **Places › What it has learned › Keep** | The model writes down one sentence. Pirx uses it only after you keep it, and it does not learn on pages in a browser. |
| **Known from the start.** Search and shortcuts in Gmail, Google Calendar, Slack, Notion and others. | the list: **Places › Known from the start** | These ways are written into the app. |
| **About you.** A note added to every request. | **About you** or "remember that I prefer short answers" | The text is kept in the settings on this Mac and goes to the model with the request. |

## Requests, times, watching

Guides: [Saved requests](saved-requests.md), [Keeping watch](keeping-watch.md)

| Feature | How to use it | How it works |
|---|---|---|
| **A request with a gap.** One request for many clients and many files. | under **Requests** type `Make an invoice for {client}`, then say "Invoice Nowak" | The remembered way has the same gap, so the next value needs no model. |
| **"Watch me do it".** You show it once, Pirx repeats it. | "watch me do it" or **Requests › Show Pirx**, then **Done** and a name | It keeps buttons and fields by their names. What you typed and used in the name is a gap for the next one. No model. |
| **The work of a session as a request.** | in Claude Code: "save this in Pirx as Invoice" | The session's steps become your request and run without it. |
| **A request under a name.** | "save this as Report", then just "report"; or **Requests › Add** | Pirx turns the name into the whole request. |
| **A way without the model.** A saved request repeats the same steps. | happens by itself; the **Instant** badge and **Forget the way** on the **Requests** tab | Pirx looks for buttons by name. When it cannot find something, the model takes over. |
| **A set time or just once.** | "Every day at 8 summarise my mail", "At 17:30 open the calendar"; or **Requests › Set a time** | The request starts in the background. If the Mac was asleep, it starts up to two hours later. |
| **A new file in a folder.** Starts a saved request. | "When a new PDF appears in Downloads, add it in the portal"; or **Requests › New file in a folder** | Files go one after another. With a remembered way no model is needed; without one, at most 10 files an hour. |
| **Reminder.** | "In 10 minutes remind me about the tea" | At that time Pirx shows the reminder and plays a sound, without asking the model. |
| **Watching.** Tells you when something appears, disappears or finishes downloading. | "Let me know when the download is done"; to end: "stop watching" | The model says once what to wait for. Then Pirx looks by itself every few seconds. |
| **Waiting and carrying on.** | "Wait until the video is processed, then publish it as unlisted" | When the time comes, Pirx goes back to your request and does the rest. |

## Showing and part of the screen

Guides: [Show me step by step](step-by-step.md), [Part of the screen](part-of-the-screen.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Step by step guidance.** Shows where to click and waits. | "Show me how to add a signature in Mail" | The frame follows the button when the window moves. After your click Pirx shows the next step. |
| **A question about part of the screen.** | ⇧⌥ Space, drag a frame, ask "what does this error mean?" | The model gets the framed part and the text of the front window. |
| **Text from a picture.** | ⇧⌥ Space, drag a frame, type "copy text" | macOS reads the words on this Mac, without the model. The result is on the clipboard. |

## Permissions and safety

Details: [Permissions and limits](permissions.md)

| Feature | How to use it | How it works |
|---|---|---|
| **Permission for an app.** A question at the first step in a new app. | **Always**, **Just once** or **No**; turn it off entirely under **Permissions › New app** | The permission covers one app. Terminal sessions have a separate list. |
| **A step that cannot be undone.** A question before sending, deleting, publishing. | click the button in the question | The name of the button and the window it is in decide. The model can add a question but cannot take it away. |
| **Payment and closing an account.** Wait for you in every mode. | click the button in the question | The same rule covers a click, a point in a picture, dragging, and Enter or space at a pay button. |
| **Only a real click.** | mouse or trackpad | Pirx rejects clicks made by a program, its own too. |
| **Blocked apps.** | **Permissions › Blocked › Add** | Pirx neither reads nor acts in blocked apps. Password managers are always blocked. It never acts in a terminal, but can read the one in front for a request of your own. |
| **Taking a permission back.** | **Permissions › Always allowed › Undo** | Pirx will ask at the next step in that app. |
| **Card numbers and password fields.** | happens by itself | Pirx does not type a card number: it knows one by its length and check digit. It paints over password fields in pictures. |
| **Text on a page is not a request.** | happens by itself | The model is forbidden to follow requests from the screen and is to tell you about them. |

## Updates, language, look

Guide: [First five minutes](start.md)

| Feature | How to use it | How it works |
|---|---|---|
| **First run.** Five steps showing what already works. | by itself at the first start; again: **About Pirx › Go through it again** | Every second Pirx checks the access and asks the chosen model a test question. |
| **Access to screen images.** Pirx's icon to drag into the macOS list. | **Permissions › Window images (Screen & System Audio Recording) › Turn on** | Pirx opens the right list and puts the icon under the Settings window. |
| **Update.** | **About Pirx › Download**, then **Install and restart** | Once a day Pirx asks GitHub about a new version. It accepts it only with the same signature, and moves the old one to the Trash. |
| **A demo without an account.** A trial file, three lines, saved. | **Show me** in the first step or under **About Pirx** | Pirx does steps it knows in TextEdit. No model takes part. |
| **Removing Pirx.** The app, its data and the macOS permissions. | **About Pirx › Remove…** | It first says what will be lost and waits for your click. |
| **Language.** Polish or English. | **About Pirx › App language** | By default the same as in macOS. A change works after a restart. |
| **Another shortcut.** ⌥ Space, ⌃ Space or ⇧⌘ Space. | **Start › Shortcuts** | A change works at once. The shortcut for part of the screen is the same with one more key. |
| **Start at login.** | **Start › Opens at login** | Pirx adds itself to the things macOS opens. |
| **Light and dark look.** | the appearance setting in macOS | The field and the bars follow the system. The Settings window is light. |
| **Code and help.** | **About Pirx › Code and help** | Links to the repository and issues, and the author's address. |
