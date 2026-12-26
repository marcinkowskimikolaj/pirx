# Add-ons: Gmail, Notion and your own MCP servers

[Po polsku](../przewodniki/dodatki.md)

An add-on gives Pirx direct access to a service, so it does not have to click through its pages. You find them under Settings › **Add-ons**. They work only when **Claude** does the thinking.

This is about services Pirx uses. To let Claude Code, Codex or the Claude app use Pirx, see [Your AI works your Mac](claude-code-codex.md).

## Services from your Claude account

1. Connect a service, such as Gmail or Notion, in the settings of claude.ai.
2. Settings › **Add-ons** › Connectors from your Claude account › **Load list**.
3. Turn on those Pirx may use. All are off at first.

**Refresh** loads the list again.

## Your own MCP servers

1. Settings › **Add-ons** › Your own MCP servers › **Add**.
2. Enter a name and an address or a command. An address begins with `https://`, or `http://localhost` for a server on this Mac. A command, such as `npx package`, runs a program on this Mac.
3. Turn on the switch. A new server is off at first.

Add only servers you trust: a command runs with the same rights as your other programs.

## What Pirx asks

| What the add-on does | What happens |
|---|---|
| reads | a question: **Always**, **Just once** or **No** |
| changes something | a question every time |

You can take back an **Always** under Settings › **Permissions** › **Always allowed** with **Undo**.
