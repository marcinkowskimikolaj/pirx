# Places

[Po polsku](../przewodniki/miejsca.md)

Under **Places** you tell Pirx how to do things your way in a given app or site, and see what it knows about them. Pirx uses this when it works there.

![The Places tab: rules, maps and open apps](../obrazy/miejsca.en.png)

## Your rules

1. Open the app or site the rule is for.
2. Settings › **Places** › Your rules › **Add**.
3. Choose the place and write what Pirx should do there.

| Where | Rule |
|---|---|
| Mail | put invoices in the Accounting folder |
| Notes | add shopping to the top of the note Home |
| a shop | show only offers with free delivery |

A rule applies from your next request in that place.

## Maps

A map says where a place has its search, how to select many things at once and which buttons matter.

- **Look around** next to an open app: Pirx looks for about 30 seconds and changes nothing. It then shows you the map, and you keep or discard it.
- **Show** opens a map, the bin deletes it. Next to it you see how many requests it was used in.
- **Offer this in new places**: Pirx asks by itself when you open it in an app it does not know.

## What it has learned

When a task takes the long way round, Pirx notes a shorter one. It only uses the hints you **Keep**. The switch **Learns** turns this off. It does not learn from sites in a browser, so that no page can plant something for good.

## Known from the start

Gmail, Google Calendar, Docs and Maps, YouTube, Slack, Notion, VS Code, Obsidian, Thunderbird, Finder and Mail: Pirx already knows the search and shortcuts there.

Everything is kept on your Mac, in `mapy.json` and `wskazowki.json`. The model gets only what concerns the place Pirx is working in.
