# Targrid Roadmap

Strategy: [STRATEGY.md](../STRATEGY.md) · Architecture: [architecture.md](architecture.md) · Historical source: [implementation strategy §11–§12](../docs/IMPLEMENTATION_STRATEGY.md#11-migration-plan)

<!-- Status is derived: a change is done when archived; a milestone is done when its changes are done and its exit criteria pass. Do not add status checkboxes for changes. -->

Milestone IDs keep the implementation strategy's numbering (M0–M6), so they match the CE-era plans and qualification evidence. M2 and M3 were planned as independent after M1; M5 was explicitly authorized before the Scanner milestones ([§11](../docs/IMPLEMENTATION_STRATEGY.md#11-migration-plan)). "(user)" marks a criterion only the user can verify: anything that needs the game running, a real saved game screenshot, or a clean Windows machine. Agents never run those checks ([AGENTS.md](../AGENTS.md)). Until the user reports a result, it is unverified, never passed.

A change that names a GitHub issue resolves it through its PR: the PR description links the issue with a closing keyword (`Closes #41`), so merging the PR closes the issue, and the PR's body says what of the issue it delivers. If the PR delivers only part of the issue, it links it with `Refs #N` instead, and the issue says what is left.

**Rules for M9 and every milestone after it** (owner decisions 2026-11-01 and 2026-12-01):
- Nothing is drawn over the game. "Stay on top" for Targrid's own opaque window is allowed; a transparent, borderless or click-through map is not. No global in-game hotkeys: every key in this plan works only while Targrid's window has focus.
- No squad features (shared positions, item needs or raid planning) and no live position on a phone. Peer-to-peer party tracking was rejected on 2026-12-01 as a security risk; any sharing between players waits for the optional service (M23 to M25).
- The desktop app needs no server and no account. Features use only the game's log files, the screenshot folder, the player's own input and public data from two hosts: tarkov.dev, and GitHub for the pinned map sources (M12) and the opt-in update check (M13).
- No webview. Every screen is Flutter, and the Ember theme stays.

## Now: M11 - quest planning

Promoted to Now at the M10 close on 2026-11-30 and planned with the owner the same day. The owner chose at the M9 close to split M11 when it became Now; the first change below was added before that split. On 2026-12-01 the owner moved the suggestion list view to M14: `add-quest-suggestions` stays here as rules only, with season 1 availability added.

The player sees how to reach the quests they want. A quest tree draws each trader's quests as a prerequisite graph: selecting a quest traces the path that unlocks it, a search finds which quest rewards an item, and right-click sets a quest's state by hand. Next-quest suggestion rules give their reasons: what the quest unlocks, whether it counts toward Kappa or Lightkeeper, whether it can be finished now, and what still locks it. M14 shows them as a list. The milestone also shows Kappa, Lightkeeper and trader loyalty progress. Builds on M9's rules.

**Exit criteria**:
- Fixture tests on frozen tarkov.dev data prove that every prerequisite edge is in the graph and the graph has no cycles, that the unlock path lists the full chain, and that the reward search finds every quest that rewards an item. (agent)
- A right-click state change goes through the event store and survives a restart, and the newest change wins. (agent)
- Suggestion fixtures prove each reason, and a quest with unknown inputs is never called finishable now. (agent)
- Season 1 fixtures prove that a quest unlocked by a trader level or a talk with the trader stays locked until that requirement is met, with the reason named, and that taking one quest of a pick-one group locks the others. (agent)
- Kappa and Lightkeeper counts match the catalog flags on fixtures, and a quest with an unknown Kappa or Lightkeeper flag counts as unchecked, the same rule as change 4. (agent)
- Loyalty fixtures prove the next level's requirements are listed, and standing is never shown as met. (agent)
- Correction fixtures prove that a corrected quest replaces the catalog's copy, a missing quest is added once, and a correction the catalog has since caught up with is reported, not applied twice. (agent)
- Layout tests with the real fonts show that tree nodes and edges don't overlap at 960 px wide and at full width. (agent)
- CI is green on main: analyze, the offline suite and qualification. (agent)
- The tree matches the owner's in-game quest state, tracing a path and the reward search give the right quests, and the Kappa, Lightkeeper and loyalty numbers match the game. Whether suggestions make sense in play is checked in M14, where the player first sees them. (user)
  - [ ] The owner opens Targrid with their own progress, switches to Quests, and checks against Escape from Tarkov's in-game quest list that the tree's chains, recorded states and unlock paths match their quest state for at least two traders. Agents never launch or touch the game for this, and the result stays unverified until the owner reports it.

**Changes** (in order):
1. `refactor-map-floor-state` - one pure module in `lib/domain` holds the selected floors, the Auto flag and the resolved player floor. `MapController` keeps one state per map; the workspace and floor rail read it. Behaviour stays the same except that, with Auto on, a player position received before the map loads applies as soon as the map binds. Expose one public function for marker ownership: an explicit floor owner wins; otherwise classify by position. Use or remove `MapFloorPolicy.overlays`, `MapFloorPolicy.selectableFloors`, `MapFloorSelection.followPosition()` and `MapFloorSelection.select()`. Floor keys and focus stay where they are. Added by the owner on 2026-11-28 from the weekly architecture review. Merged in [PR #151](https://github.com/sh1ny/blackgrid/pull/151) and archived on 2026-11-29.
2. `add-quest-graph` - rules only, in `packages/targrid_progress`, with no UI: each trader's prerequisite graph, the chain of quests that unlocks a given quest, what each quest unlocks, and a reward index from item to quests. The catalog parses `taskRequirements` and the Kappa and Lightkeeper flags but not quest rewards, so this change adds rewards to the catalog and to the frozen fixture. M9 built its rules package before any UI too, and that worked.
3. `add-quest-tree` - the view: each trader's graph. Selecting a quest highlights the path that unlocks it, a search finds which quests reward an item, and right-click sets a quest's state through the existing manual-progress event store.
4. `add-quest-suggestions` - rules only, in `packages/targrid_progress`, with no UI; M14 adds the list view. Next-quest suggestions, each with its reasons: what the quest unlocks, whether it counts toward Kappa or Lightkeeper, and whether it can be finished now, from M9's availability rules. Season 1 availability is part of the same rules: since game patch 1.1.0.0 most side quests unlock in groups per trader loyalty level, which tarkov.dev carries as `traderRequirements` (the level) and `otherRequirements` of type `dialogue`. A quest with no prerequisites and level 0 is therefore not startable by default, and a lock says why: a trader level, a talk with the trader, or a pick-one group. Unknown inputs show as unchecked, never as finishable. Season 1 availability added by the owner on 2026-12-01.
5. `add-progress-goals` - Kappa, Lightkeeper and trader loyalty progress in the Quests area's Progress view, so M14 only restyles it. Loyalty shows the current hand-entered level, including level 0 where the catalog lists it, and what the next level needs. Season 1 removed sales volume in patch 1.1.0.0, so Targrid does not show money spent. The logs do not give standing. Show it as unchecked, with no hand entry, until M15 can read it from a trader screenshot (owner decision, 2026-12-01).
6. `fix-quest-reminder-late-map-data` - corrective entry from [#123](https://github.com/sh1ny/blackgrid/issues/123). When map data loads after a queue starts, the quests reminder stays on "waits for map, quest or progress data", because it learns a map's quest objectives through a callback that can't notify. `MapController` answers which quest objectives a map shows from `MapMarkerMetadata`, `AlertsController` listens to it, and the separate marker parser goes. Advances no M11 exit criterion.
7. `add-quest-corrections` - a hand-kept file of missing or corrected quests that Targrid merges into the tarkov.dev catalog on load. tarkov.dev lags behind new and reworked quests: Keep Them in Line (Mechanic, game 1.3.5) is missing, and Make Amends and To the Light - Getting Acquainted have been missing since October ([the-hideout/tarkov-data-manager#886](https://github.com/the-hideout/tarkov-data-manager/issues/886)). Each entry records the game version and date it was seen and uses a provisional key of our own; once tarkov.dev adds the quest, its tarkov.dev ID takes over and the entry is dropped. The proposal says how a provisional entry is matched to the tarkov.dev quest that replaces it, and how quest states recorded against the provisional key move to the tarkov.dev ID. The data comes only from the game's own task screen, entered by hand: no game memory, network traffic or server reads, and nothing copied from the wiki, TarkovForge, SPT dumps or other trackers' overlays without a licence check and the owner's OK. Prerequisites and unlock chains may stay empty when the task screen doesn't show them. Reading the task screen from a screenshot is out of scope, a possible later idea. Builds on change 2's catalog. Added by the owner on 2026-11-30.

## Next: M12 - maps on the player's PC

Targrid stops shipping map art. On first run, one click downloads the pinned source files and prepares the maps on the player's PC, with the same byte-identical result CI proves today. After that, the repo and releases carry no map art, and the art is removed from git history. Labs, Icebreaker and Labyrinth images download like the rest. Every download the app makes is pinned or capped and names its host. Placed before the UI work by the owner on 2026-12-01: the public repo and releases carry art with no redistribution right asserted, and the work sits in the map pipeline and CI, away from the app shell.

**Exit criteria**:
- Offline tests with a fake HTTP client prove the host allowlist, no redirects, the size caps, a refused hash mismatch, and that an interrupted download leaves the last good maps in use. (agent)
- A release-mode test prepares every map from pinned fixtures and matches the committed pack hashes byte for byte. (agent)
- The catalog client refuses an oversized body and sends `If-None-Match`; a 304 keeps the stored data. (agent)
- `bundle:check` fails on a bundle that contains any art file, and passes on the release bundle. (agent)
- CI is green on main, and `maps:check` reproduces the pack from the cached pinned sources. (agent)
- THIRD_PARTY_NOTICES and the README describe the downloaded art. (agent)
- On a clean profile with the game closed, the owner runs the first-run download, sees the hosts named, and finds all 13 maps drawn as before, including Labs, Icebreaker and Labyrinth. (user)
- The art is gone from git history and the checks in the purge plan pass. (user)

**Changes** (in order):
1. `harden-catalog-download` (S) - a body size cap and ETag revalidation on the catalog client, the same approach the live map data client already uses (ADR-0035). First, because the map download reuses the same rules.
2. `add-runtime-map-art` (L) - the app side. A file-backed pack loader; a downloader with a host allowlist (tarkov.dev and GitHub), no redirects, and per-file and total size caps; source files pinned by SHA-256; the normalize and vector compile step the repo runs today, moved into the app and run in an isolate, with output hash checks; a source cache and generation store. Settings gets a Maps section. First run is one click that names the hosts and shows progress per map. A map is usable as soon as it is ready, and during an update the old map stays usable until the new one is complete. A release-mode test proves byte-identical output. New ADR; amends ADR-0005, ADR-0033 and ADR-0035. Depends on 1.
3. `unbundle-map-art` (M) - the repo and CI side. The pack format marks art as downloaded and keeps its hashes; the repo stops committing art and source copies; `maps:check`, `maps:rebuild` and `maps:artwork:refresh` fetch pinned sources into a hash-checked cache (an Actions cache on CI); `bundle:check` fails if a release contains art; THIRD_PARTY_NOTICES says the player downloads the art and releases don't bundle it. Amends ADR-0024, ADR-0025, ADR-0033 and ADR-0034. Depends on 2.

Changes 2 and 3 ship in one release; no release goes out between them.

**History purge** (run by the owner, not a Specwright change): after change 3 merges, remove the art from git history. It rewrites public history, so it needs a short plan first, written as a doc under `docs/plans/` once change 3 merges: a backup, a note for existing clones and forks, and a check that release tags still build. The owner reviews the plan and runs the purge.

## Later

The milestones below run in this order after M12. M13 to M25 were renumbered on 2026-12-01 when the owner approved this plan; see [Renumbering](#renumbering-on-2026-12-01).

Exit criteria for M13 to M16 are drafts; each is confirmed when its milestone becomes Next. From M17 on, they are drafted then, as with every milestone so far.

### M13 - one frame

The whole app gets one frame, following the UI pass design the owner approved on 2026-12-01: a labelled rail on the left for every area, the area's views as tabs in the top bar, a right-hand inspector with tabs, and a status bar that says whether the screenshots folder is being watched. The answer strip becomes a card that appears when there is a current item and stays first on the Scanner. Ember stays; amber marks only the selection and the one primary action. Areas still to come show dimmed in the rail, so the frame doesn't change shape later.

**Exit criteria** (draft):
- Layout tests with the real fonts show the rail, top bar, inspector and status bar at 960 px and full width, with no overflow, in both Ember rooms. (agent)
- Widget tests prove the answer card appears on Map only with a current item and stays first on the Scanner. (agent)
- Every price and count in the player-facing text specs uses thousands separators; no input, picker or list uses the serif. (agent)
- Settings tests prove that a second edit during a save is queued and applied. (agent)
- Palette tests find items, quests, maps and commands; key tests prove the keys do nothing while another window has focus. (agent)
- The update check makes no request when its switch is off, and never downloads or installs. (agent)
- CI is green on main. (agent)
- The owner uses every area in the new frame between raids and in a raid, on a second monitor and alt-tabbed, and signs it off against the mockups. (user)

**Changes** (in order):
1. `refactor-settings-write-path` (S) - from old M13: give Settings one write path and put each section behind its own interface. Queue a second edit while a save is running instead of refusing it; update the refusal test in `test/application/app_services_test.dart`. The owner first chose this for `add-screenshot-cleanup` on 2026-11-21, but it did not land there; added again by the owner on 2026-11-28 from the weekly architecture review. First, because the new frame moves Settings into the rail and adds sections.
2. `design-ui-pass-foundation` (S, docs) - DESIGN.md entries for the labelled rail, data table, answer card, guide card, raid clock, spot styles, command palette and empty states; amended X10 (answer strip) and X11 (top bar); a new ADR for the app frame.
3. `fix-number-and-text-styles` (S) - thousands separators on every price and count, tabular figures, and the serif kept for titles only (not inputs, pickers or lists). Depends on 2.
4. `redesign-app-shell` (M) - the labelled rail, area tabs, the labelled inspector toggle, the status bar items, and the answer card in place of the strip. Keys 1 to 5 and "," switch areas while Targrid has focus. Stats, Import and Settings move to the rail. Depends on 1 and 2.
5. `add-empty-and-error-states` (S) - every empty, loading, error and offline state says what is going on and what to do, in the player's words; a map with no visible markers says why. Depends on 4.
6. `redesign-map-inspector` (M) - Raid, Plan, Markers and Pins tabs; marker group chips and detail switches stay in the inspector (owner decision C2); quests show only this map's objectives. The Plan tab stays empty until M16. Depends on 4.
7. `add-command-palette` (M) - Ctrl K searches items, quests, maps and commands; item rows carry the price and the verdict; ? opens the shortcuts sheet. Keys are set in Settings, including old M13's "jump to player" and "fit map" keys, and work only while Targrid has focus. Depends on 4.
8. `add-update-check-and-whats-new` (M) - an opt-in daily check for a new release that never installs on its own, with its own switch in Settings and an ADR on what the request sends; a What's New dialog built from the release notes; Settings shows the real version. Depends on 4.

### M14 - quests in the new frame

The Quests area answers "what can I do now, and where". A list comes first, the tree is the second view, and progress is the third. Quest rows carry trader portraits and quest pictures.

**Exit criteria** (draft):
- Picture cache tests prove the host check per picture kind, the size cap, the shared backoff after a connection failure, and the cache budget. (agent)
- List fixtures prove every quest lands in exactly one of Available now, Active, Locked and Done, and every locked quest names its reason. (agent)
- Layout tests with the real fonts cover the list, tree and progress views at 960 px and full width. (agent)
- CI is green on main. (agent)
- The owner checks the list against the in-game quest list for at least two traders, and the suggestions make sense in play (moved from M11). (user)

**Changes** (in order):
1. `extend-picture-cache` (M) - trader portraits and quest pictures join the item icon cache under its rules: links only from the catalog, only from tarkov.dev's asset host, downloaded on first show. Adds one offline backoff shared by every picture download. Amends ADR-0022.
2. `add-trader-portraits` (S) - trader monograms with a state ring everywhere, replaced by the cached portrait once it is there. Depends on 1.
3. `add-quest-list-view` (M) - the List tab, moved here from M11's `add-quest-suggestions`: traders with their level and available count; Available now, Active, Locked and Done; grouping by map; the next-raid suggestion; lock reasons from M11's season 1 rules. Depends on 2 and M11 changes 4 and 5.
4. `redesign-quest-tree` (S) - clearer done, open and locked states, the selected path drawn stronger, a minimap, and the shared quest inspector. Depends on 2 and 3.
5. `restyle-quest-progress` (S) - M11's progress view in the new frame's data table and progress bars. Depends on M13.

### M15 - scanning from screenshots

The Scanner reads only the screenshots the player takes in game. The mouse hook, the scan hotkey and Targrid's own window captures go away, and every other screen capture moves to the same model. Taking a screenshot to scan is a slower step; the owner accepts that to keep Targrid far from anything that could look like a cheat tool. The same milestone fixes the OCR misses since game patch 1.3.5. Placed after the quests view by the owner on 2026-12-01; it moves up if the example screenshots arrive early and the misses hurt play.

**Prerequisite:** the owner's example screenshots of the 1.3.5 misses. They become the test cases for the OCR pass, and change 2 cannot start without them.

**Exit criteria** (draft):
- The offline audit test proves no global input hook and no window capture remain. (agent)
- Fixture tests on the owner's 1.3.5 examples and the existing corpus show the misses fixed and no new false positives. (agent)
- Fixture tests find the inspect window anywhere on a full screenshot, handle two open windows and a partly covered one, and refuse a screenshot with none. (agent)
- Cleanup tests prove a screenshot being read is never deleted. (agent)
- CI is green on main, including qualification. (agent)
- The owner scans items in play from screenshots, the answers are right, and the time from screenshot to answer feels acceptable. (user)
- The owner runs first run on a clean profile with the game closed. (user)

**Changes** (in order):
1. `add-market-price-history` (S) - the catalog keeps the 24 h average, the lowest current offer and the 48 h change for each item, with a guard against outlier offers, and stores one daily point per item for a 7-day line (it can start empty). The verdict reads the same average.
2. `change-scan-input-to-screenshots` (L) - one change, as the owner asked. Every new screenshot is checked for an open item inspect window, found anywhere on the full screenshot, and that item is scanned. Read trader standing from a screenshot of the trader screen. The mouse hook, scan hotkey and window capture are retired. Raid panels and any other capture move to screenshots. Screenshot cleanup never deletes a file the scanner is reading. The OCR reliability pass runs on the owner's examples and finds whether the misses come from the new game UI (fonts, layout, scaling) or from recognition. The latency target is measured from the file being written, not from a key press. New ADR; replaces ADR-0010, ADR-0014, ADR-0016 and ADR-0019, and amends ADR-0012 and ADR-0013.
3. `redesign-scanner-workspace` (M) - a three-step strip (open the inspect window, take a screenshot, read the answer); verdict and reason first; four price cells; compact "Needed for" rows; the 7-day price line; a screenshot feed with reading, read, "Is it one of these?" and "No item in this screenshot" states. Depends on 1, 2 and M13.
4. `add-first-run` (M) - first run checks the game folders live, runs M12's map download, tests the Scanner with one screenshot and reads progress from the logs. It carries old M13's setup and troubleshooting guide, in the app and the README: the screenshot key (Steam players should avoid F12), the logs folder, OneDrive moving screenshots, the launcher's "Clear Cache" deleting old logs, and the Windows "unknown publisher" warning. Depends on 2 and M12.

### M16 - in-raid guidance

The map guides the player in a raid: a raid clock, distance and direction to any target, a raid plan with its stops in order, and markers that say what they are before a click. Old M13's marker preferences and temporary markers land here.

**Exit criteria** (draft):
- Fake-clock tests prove time left, end time and Tarkov time for both sides, and that the clock follows M7's rule for the same raid across reconnects. (agent)
- Geometry fixtures prove distance, turn and height, including floors and the 180-degree case; a reading older than its limit says so. (agent)
- Plan fixtures prove the stop order with floors counted, the bring list and the hand-in list; a plan survives a restart. (agent)
- Spot fixtures prove one-of-several grouping and counts from the map data. (agent)
- CI is green on main. (agent)
- In play, the owner follows the guide to an extract and runs one raid from a plan. (user)

**Changes** (in order):
1. `add-raid-clock` (M) - a top-bar chip with a popover. In a raid: time left, end time, time in raid, the run-through mark and Tarkov time. Between raids: Tarkov time for both sides, the scav cooldown, the map's bosses and their chances, raid length, the armored train and the last raid. Time left is the map's raid length minus time in raid (ADR-0031). The train row ships later if no schedule source exists.
2. `add-objective-glyphs-and-spot-styles` (M) - one glyph per objective type (go to, find, hand over, stash, mark, eliminate, use, extract), in Targrid's own icon set; quest spots drawn as exact, area, or one of several, with the count; floor choice uses the bottom of a zone's height band. Amends ADR-0023.
3. `add-guide-to-target` (M) - distance, turn and height to any selected extract, transit, pin or quest marker, from the position, facing and height in the newest screenshot's file name; "turn around" near 180 degrees; the player marker drawn above all others; the card says how old the reading is and which screenshot it used. Extract lists show distances.
4. `add-raid-plan` (L) - the player picks quests for this raid; Targrid orders the stops by distance, counting floors and height, lists what to bring, shows the next stop on the Raid tab, and lists quests ready to hand in after the raid. Plans are stored locally with progress; an ADR decides whether a plan is a progress event or its own table. Depends on 2, 3, M13 change 6 and M11 change 4.
5. `add-map-hover-hints` (S) - hovering a marker shows what it is, which quest, the distance and the floor before any click; one-of-several spots say "1 of 3". Depends on 2 and 3.
6. `add-per-map-marker-preferences` (S) - from old M13: each map keeps its own marker filters and sizes, restored when it opens, with a reset; the player and quest markers get their own sizes. Lives in the inspector's Markers tab.
7. `add-temporary-markers` (S) - from old M13: a few one-click markers that clear at raid end.

### M17 - hideout

Old M12, drawn in the new frame with Stations, Crafts and Barters tabs. Moved after in-raid guidance by the owner on 2026-12-01, so its screens are built once, in the new frame.

- An overview of all stations with their levels and upgrade requirements, have and need counts and the cost to finish, the bonuses scaled by Hideout Management, and a history of finished crafts.
- Every craft the built stations can run, ranked by profit per craft and per hour, with favourites and an item filter. Inputs are costed by the cheapest cash or barter route, and outputs at the Flea price after fees. The Flea fee is one shared calculation: tarkov.dev's current fee rates and base prices, scaled by the Intelligence Center level and Hideout Management. The M20 sales ledger ([#87](https://github.com/sh1ny/blackgrid/issues/87)) and the M21 build prices reuse it.
- Timers the player starts by hand for crafts, the Bitcoin Farm, the Water Collector filter and the Scav Case, with a "ready to collect" alert. The game logs no craft events: craft actions go out as the generic `items/moving` request with no body in the logs, and there are no hideout notifications (checked in the user's logs on 2026-11-01). Trader restocks are not logged either.

Builds on M9's hideout levels and M13's data table.

### M18 - market and ammo

The Market area for planning between raids: items, ammo and traders, every number with its age.

1. `add-market-browser` (L) - the Items tab: categories, a filter, sorting by per-slot value, price or 48 h change, and an inspector with sell and buy routes and who needs the item. Depends on M15 change 1 and M17's fee.
2. `add-ammo-browser` (M) - the Ammo tab: rounds by caliber with damage, penetration, armor damage, fragmentation, speed, tracer, the cheapest price and where to get it. Depends on 1.
3. `add-trader-browser` (M) - from old M15: stock, prices, resale profit per unit and per restock, favourites, hidden items and restock timers started by hand. Depends on 1.
4. `add-ammo-armor-chance` (M) - the estimated chance to penetrate armor classes 1 to 6 at full durability, labelled an estimate, with the number always printed. Its own change, after the formula is checked against known values (owner decision 2026-12-01). Depends on 2.

### M19 - loot, extracts and keys

Old M14, with a key card first.

1. `add-key-card` (M) - a lock's card shows the key's price and where to buy it; "Highlight its locks" dims every other lock; an item's card lists the maps a key is used on.
2. Owned keys: the player marks the keys they own, stored with their progress, and the Locks list and the map highlight the doors those keys open, reusing the highlight from 1.
3. A loot filter by item, showing only the places a chosen item can spawn and combining with the container filters, plus the items each container type can hold. How much of this is possible depends on tarkov.dev's spawn data.
4. Each extract's requirements: time of day, faction, required items and switches. Extracts the player cannot use now are drawn differently, and a filter shows only PMC, Scav or co-op exits. Builds on M8's popups and faction colours.

### M20 - stats and sales

Old M15, without the trader browser (now in M18).

- A wipe summary: quests over time and per trader, quest XP and roubles earned, craft profit, and the found-in-raid items the hideout still needs. It can be exported as an image.
- Raid history from the logs: raids per map and per week, the most played map and the busiest day. Queues that never became raids can be removed. Extends M7's local stats.
- A Flea sales ledger ([#87](https://github.com/sh1ny/blackgrid/issues/87)), its own change: every sale with time, item, count, buyer, roubles received, the listing fee and net profit. The fee comes from M17's calculation and is shown as an estimate. A posted offer's whole fee counts once, even when only part of the offer sells. Stats from the player's own sales only: their best items and periods per wipe, and their top items in each period (week of wipe, day of week, time of day). Reading the exact fee from the offer screen is a possible later addition. Extends M7's local stats.

### M21 - loadout

A Loadout area for weapon builds, from tarkov.dev data only. It reads nothing from logs or screenshots, so it can later move to the web app too. It comes after Market and Hideout because build prices reuse M17's fee and M18's price routes.

1. `add-weapon-mod-catalog` (M) - the catalog keeps weapon and mod properties, slots with their allowed items and required flag, conflicts and default presets; the frozen fixture grows to match. No UI. First, because the data is the blocker; it includes a check of the payload size per mode.
2. `add-weapon-build-rules` (M) - a plain Dart package: what fits a slot, conflicts, missing required slots, starting from the default preset; summed ergonomics and weight, recoil after the parts' modifiers, accuracy, and the total price. Fixture tests on real weapons with nested slots and conflicts. Depends on 1.
3. `add-weapon-builder` (L) - a weapon picker, a slot tree with cached icons, a part picker that shows only parts that fit and that the player can buy now, the stats panel, and a clear "won't work" marker for an empty required slot. Depends on 2 and M13.
4. `add-saved-builds` (S) - builds saved locally with progress, named, with a short build code to copy. Depends on 3.
5. `add-build-price-sources` (S) - the cheapest way to get each part at the player's trader levels or on the Flea, and the build's total, with M17's fee. Depends on 3.

Only stats Targrid can compute from tarkov.dev data are shown; no values are taken from game files. An optimizer that picks parts within a budget is a possible later L change.

### M22 - portable progress

Old M16. Progress moves between machines without a server. First comes export and import of a progress file, then sync through a folder the player already has (OneDrive, Dropbox). Conflicts are settled by M9's newest-change-wins rule. Saved raid plans (M16) and saved builds (M21) travel with progress.

### M23 - Targrid Service

Old M17. An optional hosted service that holds only the progress event history, for players who want the web and mobile apps. The desktop app keeps working fully without it. It needs before launch:

- sign-in with passkeys or a trusted identity provider so we store no passwords if we can avoid it, two-factor sign-in if passwords are used, and a separate revocable sign-in per device, kept in Windows' protected storage;
- encryption in transit and at rest, with per-account access enforced on the server;
- rate limits and abuse protection, and security logging that stores no more personal data than needed;
- account export and deletion (GDPR);
- dependency and secret scanning in CI, and a security review;
- a plan for hosting, domain, email, backups, monitoring, support and running costs (donations or supporter tiers).

It never holds game logs, screenshots, scan images or anything else from the player's PC. Any sharing between players would go here; peer-to-peer party tracking stays rejected.

Starts only once the desktop features are solid and the cost plan exists.

### M24 - Targrid Web

Old M18. A Flutter web app built on M9's rules package. It covers quests, objectives and counters, hideout levels, needed items and keep/sell lists, Kappa and Lightkeeper progress, the quest tree, owned keys and timers started by hand, and possibly the Loadout area. It has no live position, no scanner and no log reading. Whether it gets a planning map without position is still open. Needs M23.

### M25 - Targrid Mobile

Old M19. A Flutter phone app with the web app's scope and small-screen layouts, built after the web app proves the sync. Needs M23.

### Other

- `add-window-behaviour` - tray, stay on top and start minimized. Moved out of M10 by the owner on 2026-11-26.
- Goons reports to tarkov.dev (a one-click, confirmed report that sends the map, mode, raid time and account ID). Deferred by the user on 2026-10-30.
- After 1.0: the issues the M4.6 sweep defers to after 1.0.
- Needs testers besides the user (moved out of M6 on 2026-10-30):
  - Clean-machine qualification of the release bundle: packaged DLLs, models, artwork and notices on a fresh Windows machine.
  - The full display and mixed-monitor matrix. The M2 corpus covers 3440×1440 only.
  - The user-only checks M3 waived and M5 left pending: real saved panels, extract and transit highlights, and automatic floors.
  - The [§14](../docs/IMPLEMENTATION_STRATEGY.md#14-definition-of-done) definition of done, which depends on the checks above.

### Renumbering on 2026-12-01

The owner approved this order on 2026-12-01. Milestones from M12 on were renumbered to keep the IDs in order; documents written before that date use the old numbers.

| Old | New |
|---|---|
| M12 hideout | M17 |
| M13 map comfort | split: the settings write path and the keys go to M13, the setup guide to M15, marker preferences and temporary markers to M16 |
| M14 loot, extracts and keys | M19 |
| M15 stats and traders | M20 (stats and sales); the trader browser goes to M18 |
| M16 portable progress | M22 |
| M17 Targrid Service | M23 |
| M18 Targrid Web | M24 |
| M19 Targrid Mobile | M25 |

New milestones: M12 (maps on the player's PC), M13 (one frame), M14 (quests in the new frame), M15 (scanning from screenshots), M16 (in-raid guidance), M18 (market and ammo) and M21 (loadout).

## Release versioning (`add-release-versioning`)

Decided with the user on 2026-10-08 and recorded in [ADR-0009](../docs/adr/0009-release-versioning.md): SemVer `v` tags, `-beta.N` prereleases for user-only checks, and a commit-count build number. Its changelog with one entry per merged PR was replaced by release notes taken from each change's proposal ([ADR-0029](../docs/adr/0029-release-notes-come-from-each-proposal.md)). Its one minor version per milestone close was dropped on 2026-11-25: the owner decides when to release, and a release can come in the middle of a milestone ([ADR-0051](../docs/adr/0051-releases-are-timed-by-the-owner.md)).

Release flow (local steps; details in the [README](../README.md)):

- `mise run release:prepare -- <version>` - checks a clean, current `main`, runs the offline gates, then commits `chore(release): v<version>` on `release/v<version>`.
- `mise run release:tag` - after the release PR merges, tags the merge `v<version>` and pushes the tag as the configured GitHub login.
- `mise run build:release` - builds the Windows Release bundle with the version and build number, then runs `bundle:check`.
- `mise run release-notes` - previews the next release's notes, built from the archived proposals' `## Release Notes` sections ([ADR-0029](../docs/adr/0029-release-notes-come-from-each-proposal.md)); `release:prepare` then needs a release summary.

M6 moved the builds to CI: a pushed `v` tag publishes a GitHub Release with a zip and an installer ([ADR-0024](../docs/adr/0024-hosted-ci-runs-every-offline-gate.md), [ADR-0025](../docs/adr/0025-release-packaging.md), [ADR-0026](../docs/adr/0026-releases-published-by-a-tag-workflow.md)). Code signing waits on [#66](https://github.com/sh1ny/blackgrid/issues/66).

## Done

- M0 - reference qualification and provenance - 2026-10-06 ([PR #1](https://github.com/sh1ny/blackgrid/pull/1), [PR #2](https://github.com/sh1ny/blackgrid/pull/2)) - [plan](../docs/plans/2026-10-05-1006-test-m0-reference-qualification-plan.md), [evidence](../docs/qualification/m0/) - Delivered the rights-gated dossier, protocol and validators. The reference baseline, labelled corpus and display matrix remain unverified or blocked; that did not block authoring new code, and the remaining checks now sit in M2, M4 and M6.
- M1 - shared shell and decision foundation - 2026-10-06 ([PR #3](https://github.com/sh1ny/blackgrid/pull/3)) - [plan](../docs/plans/2026-10-06-0242-feat-m1-manual-item-decisions-plan.md), evidence: no `docs/qualification/` record; offline tests and [`integration_test/m1_windows_smoke_test.dart`](../integration_test/m1_windows_smoke_test.dart) - The conservative decision engine, mode-scoped catalog, read-only Tracker and DPAPI credentials landed as pure, testable layers that Scanner can reuse.
- M3 - native map proof - 2026-10-06 ([PR #4](https://github.com/sh1ny/blackgrid/pull/4)) - [plan](../docs/plans/2026-10-06-1026-feat-m3-native-map-proof-plan.md), [evidence](../docs/qualification/m3/STATUS.md) - The native renderer was proven on Interchange, Labs and Icebreaker and chosen over a WebView. Delivered under the user's explicit verification waiver: full qualification is not claimed.
- M5 - complete useful native Map - 2026-10-07 ([PR #7](https://github.com/sh1ny/blackgrid/pull/7)) - [plan](../docs/plans/2026-10-07-0050-feat-m5-independent-useful-map-plan.md), [evidence](../docs/qualification/m5/STATUS.md) - All 13 maps were promoted and the user's live map/position check passed. Functional parity with the user's reference companion replaced stricter blocking gates (publisher-deleted `<use>` ids, Windows.Media.Ocr for raid panels). The real saved-panel check is still pending. (user)
- M2 - capture/recognition proof - 2026-10-17 ([PR #9](https://github.com/sh1ny/blackgrid/pull/9), [PR #18](https://github.com/sh1ny/blackgrid/pull/18), [PR #22](https://github.com/sh1ny/blackgrid/pull/22), [PR #26](https://github.com/sh1ny/blackgrid/pull/26), [PR #27](https://github.com/sh1ny/blackgrid/pull/27), [PR #31](https://github.com/sh1ny/blackgrid/pull/31), [PR #32](https://github.com/sh1ny/blackgrid/pull/32), [PR #35](https://github.com/sh1ny/blackgrid/pull/35)) - [corpus runner](../docs/qualification/m2/CORPUS.md), evidence in the archived [`fix-title-crop`](changes/archive/2026-10-17-fix-title-crop/evidence.md) - Agent checks passed on `0.1.0+301` (bundle check, native barrier and capture-geometry fixtures, notices). The user passed the clean-machine check, the independently labelled 50-case 3440×1440 corpus and the live retest (session `20261017-130909`: 7 live accepts, no false positives, no dropped triggers). Corpus result: 31/35 items, 2 false positives, 15/15 rejects; the user waived the reference comparison because no reference baseline exists. Learned: recording live scans finds failures that hand screenshots missed (it exposed the trigger timing and title crop bugs), and every accept still comes from the full-client fallback, so placing the targeted region is M4's first change.
- M4 - complete raid-time Scanner slice - 2026-10-20 ([PR #37](https://github.com/sh1ny/blackgrid/pull/37), [PR #39](https://github.com/sh1ny/blackgrid/pull/39), [PR #42](https://github.com/sh1ny/blackgrid/pull/42), [PR #44](https://github.com/sh1ny/blackgrid/pull/44), [PR #45](https://github.com/sh1ny/blackgrid/pull/45), [PR #46](https://github.com/sh1ny/blackgrid/pull/46), [PR #47](https://github.com/sh1ny/blackgrid/pull/47)) - [evidence](../docs/qualification/m4/EVIDENCE.md) - Agent checks passed. The user's live session on `0.1.0+323` passed the targeted-share, latency, live hotkey and Map checks: with the mouse, 74.6% of accepts came from the targeted pass, targeted trigger to decision was 139.6 ms p95 and the total was 572.4 ms p95. The hotkey figures were below 20 samples and the user accepted them. The user waived the reference timing baseline and the reference corpus comparison: Blackgrid feels responsive and uses less CPU and memory than the reference companion, which they no longer run. Learned: centring the targeted region on the inspect window made the targeted pass the common path, and shared display names now end `ambiguous` instead of being false positives (ADR-0021). Some targeted passes still read the stash's filter button ([#48](https://github.com/sh1ny/blackgrid/issues/48)).
- M4.5 - player-facing polish, item icons and own map markers - 2026-10-29 ([PR #50](https://github.com/sh1ny/blackgrid/pull/50), [PR #51](https://github.com/sh1ny/blackgrid/pull/51), [PR #53](https://github.com/sh1ny/blackgrid/pull/53), [PR #54](https://github.com/sh1ny/blackgrid/pull/54), [PR #56](https://github.com/sh1ny/blackgrid/pull/56), [PR #57](https://github.com/sh1ny/blackgrid/pull/57), [PR #58](https://github.com/sh1ny/blackgrid/pull/58), [PR #59](https://github.com/sh1ny/blackgrid/pull/59)) - Agent checks passed on `main` `da08fdd` (marker provenance check: 19 icons valid; full offline suite and analyze). The user passed the map rail, item icon, requirements & uses and plain-language reads, and the Marker preferences look on re-check after `fix-marker-tile-centering`. Learned: tests that pinned tile size but not position let an off-centre layout through until the user looked, so layout criteria marked "user for the look" also get a geometry widget test where one can prove the invariant.
- M4.6 - open-issue sweep - 2026-10-30 ([PR #60](https://github.com/sh1ny/blackgrid/pull/60)) - The sweep judged all 18 open issues against `main`: #30 was closed as no longer applying, 16 were deferred to after 1.0 with the `post-1.0` label and a recorded reason, and #17 was fixed by `fix-changelog-spec`, which also stopped local `merge:` commits from showing up in the changelog. Learned: judging issues at sweep time, against current `main`, left one fix-now issue out of 18, so review-filed issues are not accepted in advance.
- M6 - Windows CI and releases - 2026-11-01 ([PR #63](https://github.com/sh1ny/blackgrid/pull/63), [PR #67](https://github.com/sh1ny/blackgrid/pull/67), [PR #68](https://github.com/sh1ny/blackgrid/pull/68), [PR #69](https://github.com/sh1ny/blackgrid/pull/69), [PR #70](https://github.com/sh1ny/blackgrid/pull/70), [PR #72](https://github.com/sh1ny/blackgrid/pull/72), [PR #73](https://github.com/sh1ny/blackgrid/pull/73)) - Agent checks passed on `main` `dc636c9`: the `ci` workflow ran every offline gate green on a hosted Windows runner; ADR-0025 records the Inno Setup installer and unsigned builds until #66; the `v0.6.0-beta.1` tag published a prerelease with the zip, the installer and the changelog notes; the committed `.ico` holds all ten sizes from 16 to 256 px; and offline tests prove that failures keep the last good data and that settings, pins, history and imports survive restart. The user picked the `hex_sweep` icon on 2026-10-31 and installed beta.1 from both the installer and the zip on 2026-11-01. Learned: with every gate on a hosted runner, a release no longer depends on the developer's machine, and the restart tests showed that one unreadable row could block startup, so stored data is now decoded one row at a time.
- M7 - raid lifecycle, timers and local stats - 2026-11-02 ([PR #76](https://github.com/sh1ny/blackgrid/pull/76), [PR #77](https://github.com/sh1ny/blackgrid/pull/77), [PR #79](https://github.com/sh1ny/blackgrid/pull/79)) - Agent checks passed on `main` `c2b28f7`: offline fixture tests prove lines and multi-byte text split across reads, both log orders and reconnects; fake-clock tests prove the timers; restart and clear tests prove settings and stats survive. The user reported the raid state line working on `0.6.0+384` (2026-11-01) and the timers and local stats on `0.6.0+386` (2026-11-02, a short test). Learned: reconnects make "the same raid" a cross-cutting rule (lifecycle, timers and stats each had to agree on it), and a mid-raid clear followed by a reconnect and a restart can still recount one raid, accepted as [#80](https://github.com/sh1ny/blackgrid/issues/80).
- M8 - map labels and popups - 2026-11-08 ([PR #84](https://github.com/sh1ny/blackgrid/pull/84), [PR #86](https://github.com/sh1ny/blackgrid/pull/86), [PR #88](https://github.com/sh1ny/blackgrid/pull/88), [PR #90](https://github.com/sh1ny/blackgrid/pull/90), [PR #91](https://github.com/sh1ny/blackgrid/pull/91), [PR #94](https://github.com/sh1ny/blackgrid/pull/94), [PR #95](https://github.com/sh1ny/blackgrid/pull/95)) - Agent checks passed in CI on the merged tree of `main` `7559767` (offline suite, map pack check and qualification), covering the extract label and outline painter tests, the marker bubble widget tests and the place label pack and painter tests. The user reported extract names, outlines and the map help working on `0.7.0+399` (2026-11-02), and the place labels and marker bubbles reading correctly on real maps (2026-11-08). Learned: the generation-backed rebuild with its per-map change report turned each pack change (toolchain, metadata, labels) into a reviewable regeneration, and the owner checks only the maps it lists; the full-rebuild qualification tests needed their own 10-minute timeout on CI.
- M8.5 - Ember interface - 2026-11-10 ([PR #93](https://github.com/sh1ny/blackgrid/pull/93), [PR #97](https://github.com/sh1ny/blackgrid/pull/97), [PR #98](https://github.com/sh1ny/blackgrid/pull/98), [PR #100](https://github.com/sh1ny/blackgrid/pull/100), [PR #102](https://github.com/sh1ny/blackgrid/pull/102), [PR #103](https://github.com/sh1ny/blackgrid/pull/103), [PR #104](https://github.com/sh1ny/blackgrid/pull/104), [PR #105](https://github.com/sh1ny/blackgrid/pull/105)) - Agent checks passed on `main` `0af350f`: the offline suite (3023 tests) covers the Ember rooms and theme switch, the six verdict plates, the strip geometry at wide and 960 px, the Settings page, the diagnostics moved off Map and Scanner, and the B-view Scanner. ADR-0039 covers the map role colours, and Geist and Literata are bundled with their OFL texts in the third-party notices. The owner signed off the Scanner against the B view and checked both rooms on a second monitor and alt-tabbed (2026-11-10), with follow-up fixes queued as `polish-ember-ui`. Learned: the Scanner shipped with its old inspector until the owner compared it with the mockup, so the milestone grew a seventh change. Widget tests draw text in the Ahem font, which overstates width, so layout checks that depend on width now load the real fonts.
- M9 - local progress tracker - 2026-11-20 ([PR #109](https://github.com/sh1ny/blackgrid/pull/109), [PR #110](https://github.com/sh1ny/blackgrid/pull/110), [PR #111](https://github.com/sh1ny/blackgrid/pull/111), [PR #112](https://github.com/sh1ny/blackgrid/pull/112), [PR #113](https://github.com/sh1ny/blackgrid/pull/113), [PR #114](https://github.com/sh1ny/blackgrid/pull/114), [PR #116](https://github.com/sh1ny/blackgrid/pull/116), [PR #117](https://github.com/sh1ny/blackgrid/pull/117), [PR #118](https://github.com/sh1ny/blackgrid/pull/118)) - Agent checks passed in CI on `main` `38aa0f3` and locally (analyze clean, offline suite of 3310 tests): model tests prove the event store's idempotent replay and newest-change-wins merge; `packages/blackgrid_progress` is plain Dart with fixture and gate tests on frozen tarkov.dev data; offline log fixtures prove task events, wipe replay and its refusal during a raid; found-in-raid fixture tests cover the owner's screenshot set; and no tracker token code remains in `lib`. The owner reported on 2026-11-20 that the log replay matches their in-game quest state, the checklist and manual entry work in play, Found in raid reads correctly on live scans, and the `polish-ember-ui` fixes look right. Learned: building the tracker locally first, with the rules as a plain Dart package, let the token integration go in one last change with nothing left depending on it.
- M10 - alerts - 2026-11-30 ([PR #121](https://github.com/sh1ny/blackgrid/pull/121), [PR #124](https://github.com/sh1ny/blackgrid/pull/124), [PR #126](https://github.com/sh1ny/blackgrid/pull/126), [PR #132](https://github.com/sh1ny/blackgrid/pull/132), [PR #144](https://github.com/sh1ny/blackgrid/pull/144), [PR #146](https://github.com/sh1ny/blackgrid/pull/146), [PR #150](https://github.com/sh1ny/blackgrid/pull/150)) - Agent checks passed in CI on `main` `535acb8` (analyze, offline suite, map pack check, release build and qualification): fake-clock and fixture tests with a fake audio port prove that each alert fires once, has its own switch and test button, and plays the default or a custom sound; offline tests on a temp folder prove that screenshot cleanup is off by default and, when on, deletes only that raid's screenshots after the raid ends; and the map pack check reproduced the pack byte-identically with `vector_graphics_compiler` 1.3.6 and `xml` 7.0.1. The owner reported on 2026-11-30 that the alerts sound right and fire at the right moments in play, and that screenshot cleanup removes a real raid's screenshots. Learned: the alerts reused rules that other features already had (objective done, timer deadline, log freshness), and each copy could drift from the original without a test noticing. Cleanup rejected future log times while the alerts accepted them, so the milestone grew two changes, `refactor-shared-objective-rules` and `fix-future-log-freshness`, that leave one copy of each rule.
