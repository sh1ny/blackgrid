# Quest corrections

The owner maintains [`assets/quests/corrections.json`](../assets/quests/corrections.json). Targrid reads it with the quest catalog, including offline. This change ships no real entries. The [example](examples/quest-corrections.example.json) is fixture data, not game data. Do not copy its rows into the asset.

## Add an observation

1. Open the game's task screen yourself. Use only facts you see there and type them by hand. Do not use game memory, captured traffic, server reads, screenshots, the wiki, dumps, or other trackers to fill in entries. Leave facts you cannot see out of the file.
2. Add one row per observed mode (`pvp`, `pve`, or `seasonal`) in `corrections`. Set `gameVersion` to the version you observed and `observedOn` to the date (`YYYY-MM-DD`). Give it an unused `local-quest:` key. Use up to 96 lowercase ASCII letters, digits or hyphens, starting and ending with a letter or digit. Keep that key even if the name changes.
3. For a missing quest, use `kind: "missing"`. Enter its English `title` and `traderId` (the ID of that trader in Targrid's existing catalog). Add `faction` (`any`, `bear`, or `usec`) only if you know it. Targrid uses the title and trader to find the official quest, with faction to distinguish variants when known.
   Targrid considers an official quest marked `Any` or lacking faction data a match for either faction. It excludes a quest restricted to the opposite faction. If you enter `any`, quests restricted to BEAR or USEC do not match. If several candidates remain, pin the correct `catalogId`.
4. To correct a quest already listed, use `kind: "patch"` and its `catalogId` from Targrid's existing catalog. List only facts to change in `facts`: `name`, `traderId`, `mapId`, `minPlayerLevel`, `faction`, `restartable`, `kappaRequired`, `lightkeeperRequired`, `startItemRewards`, or `finishItemRewards`. A reward is `{ "itemId": "…", "quantity": 2 }` (omit the quantity if unknown). For a missing quest omit `name`, `traderId` and `faction` from `facts`; enter them as described above. IDs refer to existing catalog entries. They are not a source for the observations.
5. Optionally add `objectives`. Change a listed objective by using its `id` and the observed `description`, `count`, `optional`, or `mapIds`. For a new objective, use `key` (a unique slug within the quest, same rules as above) with `description` and any other observed fields. Do not infer prerequisites or unlocks. A missing quest has no known chain; a patch keeps the catalog's chain.
6. Run `mise exec -- flutter test test/data/quest_corrections_test.dart` before submitting the file. The checks reject unsupported versions, malformed rows, more than 256 active rows, more than 4,096 retired rows, or files over 1 MiB. A warning at 80% of a limit means the limit needs review, not that old mappings should be deleted.

## When tarkov.dev catches up

Look in **Settings → Item and map data**. Targrid reports the matched ID. If several quests match the same title and trader, check the candidates. Add `catalogId` to the missing entry only when you can identify the right one. Targrid does not move progress while the match is ambiguous.

Remove a caught-up `patch` row. For a caught-up `missing` row, drop the observations but keep its `mode`, `key` and matching `catalogId` in `retired`. Never reuse or remove a retired key. That mapping keeps the quest's task-state history and Undo/Redo available to people who skip releases. It does not remap individual objective counts or checkmarks. Keep/sell, timers, and spoken reminders still use the upstream catalog and progress at official IDs.
