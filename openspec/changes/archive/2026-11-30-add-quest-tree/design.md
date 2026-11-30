# Quest tree design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Adds a third shell area beside the two in the IndexedStack (`lib/ui/shell.dart:405-418`). Also adds an area controller, a pure layout module, and inspector content chosen by area (`lib/ui/shell.dart:455-469`). |
| T2 State | Yes | Adds an area state machine (no mode, loading, no data, invalid, ready) and per-session view state: trader, selection, focus and reward filter. Nothing new is persisted. |
| T3 Concurrency | Yes | State writes are asynchronous appends with a pending flag and failure message per target (`lib/application/manual_progress_controller.dart:198-201,405-420`). A catalog refresh or a mode change can land during a write. |
| T4 Boundaries | Yes, inside the app | Reads `QuestGraph` and `QuestRewardIndex` unchanged. Changes two app-internal contracts: `LocalProgressAccess.appendManual`, `undo` and `redo` gain an optional `ProgressWriteFence`; `ProgressFailure` gains an optional `createdScope` that reports a wipe the failed call created; and `ManualProgressController.setTaskState` gains an optional fence and `undoOrRedo` an optional `ShownChange`; both return `ProgressWriteOutcome`: `written` with the committed `ProgressScope`, `failed` with the operation's `WriteScope`, or `dropped` (Write fence). Unfenced callers keep today's behaviour. No stored format, IPC, package or external contract changes. |
| T5 Volume | Yes | Node, edge and search-result counts grow with the catalog: up to 72 local quests per trader in the regular fixture, and 506 quests per mode. |
| T6 Risk | No | Writes go to the append-only ledger, where undo and newer records replace values without losing history (ADR-0041). No money, auth or unrecoverable data. |

TIER: FULL

## Context

See [proposal](proposal.md) for scope, and the [mockup](mockup/quest-tree.html) for every state at 1660×870 and 960×720 with the real fonts and both themes. The mockup is a prototype written for this change. Its layout code shows the algorithm below but is not to be ported line for line.

- **Shell.**
  - The area switch is a `SegmentedButton<int>` with two segments, Map 0 and Scanner 1 (`lib/ui/shell.dart:619-650`).
  - The selection is empty while Settings is open, and choosing an area closes Settings to it (`lib/ui/shell.dart:615-618,641-649`).
  - `_areaName` knows two areas (`lib/ui/shell.dart:478`), and Settings' back label uses it (`lib/ui/shell.dart:263`).
  - The IndexedStack keeps both areas mounted (`lib/ui/shell.dart:405-418`).
  - The inspector is 352 px. It is docked above 1080 px and floats with a scrim at or below (`lib/ui/shell.dart:383,393,420-428`). It shows `ScannerInspector` when `selected == 1`, else `MapInspector` (`lib/ui/shell.dart:455-469`).
  - The top bar goes compact below 1300 px (`lib/ui/shell.dart:203`). Compact search is 150 px wide (`lib/ui/shell.dart:483`).
  - The answer strip sits above the areas (`lib/ui/shell.dart:238`). Ctrl K focuses item search (`lib/ui/shell.dart:171`).
- **Progress controller.**
  - `progressCatalog` is non-null only when the catalog snapshot belongs to the effective mode (`lib/application/manual_progress_controller.dart:131-139`).
  - `disabledReason` gives 'Choose a game mode.', 'Local progress is not loaded yet.', 'Local progress could not be loaded: …', 'This wipe cannot be read.', or the read error (`lib/application/manual_progress_controller.dart:116-128`).
  - Reads run only while at least one view is attached: `attach` and `detach` count views (`lib/application/manual_progress_controller.dart:156-176`) and `_requestRead` returns early with none attached (`:577-585`).
  - `value`, `sourceLabel` ('From game logs' or 'Set by hand'), `actionLabel` ('Undo' or 'Redo' for a manual winner), `pending` and `failure` are per target (`lib/application/manual_progress_controller.dart:178-201`).
  - `setTaskState(id, null)` appends an explicit unset. It rejects an ID that is not in the catalog (`lib/application/manual_progress_controller.dart:405-420`). `undoOrRedo` acts only on a manual winner (`lib/application/manual_progress_controller.dart:428-441`). `searchTasks` returns up to 50 name matches (`lib/application/manual_progress_controller.dart:443-455`).
  - The Map workspace and the Map Quests section each attach while mounted (`lib/ui/map_workspace.dart:123-139`, `lib/ui/map_quests_section.dart:48-76`).
- **Settings.** Settings sets the same register with a dropdown. Its explicit unset action reads 'Not started', but a register with no state, cleared or never set, shows the hint 'Unknown' (`lib/ui/settings/your_progress_panel.dart:366-395`).
- **Catalog.**
  - The catalog controller has `missing, loading, current, stale, failed` (`lib/application/catalog_controller.dart:30,56`). `setMode` clears the snapshot and goes to `loading` (`lib/application/catalog_controller.dart:64-74`).
  - The snapshot holds item and trader maps and the optional progress catalog (`lib/domain/catalog.dart:456-457,474`). Catalog traders are optional and ordered (`packages/blackgrid_progress/lib/src/progress_catalog.dart:139-160,187,227`).
- **Graph rules.**
  - `QuestGraph` throws `FormatException` for a duplicate ID, an unresolved prerequisite or a cycle (`packages/blackgrid_progress/lib/src/quest_graph.dart:9-61`).
  - `forTrader` returns local tasks, external prerequisites and incoming edges (`packages/blackgrid_progress/lib/src/quest_graph.dart:80,141-152`).
  - `unlockPath` lists prerequisites first and returns null for an unknown ID (`packages/blackgrid_progress/lib/src/quest_graph.dart:88-119`). `directUnlocks` keeps each prerequisite record (`packages/blackgrid_progress/lib/src/quest_graph.dart:125`).
  - `QuestRewardIndex.questsRewarding(itemId)` gives the matching quests (`packages/blackgrid_progress/lib/src/quest_catalog_queries.dart:4,26`).
  - Prerequisite statuses are `complete, active, failed, unknown`, or null when unknown (`packages/blackgrid_progress/lib/src/progress_catalog.dart:25-37`, `packages/blackgrid_progress/lib/src/progress_catalog_tasks.dart:270-276`).
- **Fixtures and fonts.**
  - The frozen per-mode projections are at `packages/blackgrid_progress/test/fixtures/quest_graph/{regular,pve,pvp-season}_tasks.json`, parsed through the public `parseProgressCatalog` (`packages/blackgrid_progress/test/support/quest_graph_fixture.dart:17-23`).
  - `loadRealFonts()` loads Geist and Literata for layout tests (`test/support/real_fonts.dart:12-15`).
  - A real file-backed progress store is closed and reopened in `test/data/local_progress_store_test.dart:104-124`.
- **Item and map data.** The settings section is `SettingsSection.itemData` (`lib/ui/settings/settings_section.dart:13`), and `_openSettings(section:)` opens Settings at it (`lib/ui/shell.dart:127`).

## Decisions

### D1: Quests area layout

- **Choice:** Quests is segment 2, with a tree icon, after Map and Scanner. The answer strip, top bar, status bar and inspector toggle stay as in the other areas.
  - The area's main column holds a toolbar: trader chips that wrap, and a 280 px "Find quest or reward item" field at the end; at 960 px the field drops to its own line under the chips.
  - Below the toolbar is a Panel pane with a header (the trader name in Literata Title, counts and a legend) and a two-axis scrolling canvas.
  - The inspector holds the selected quest's details, or the reward matches. At 960 px it floats over the graph as on Map.
  - Clicking a quest selects it but does not open a closed inspector. Show details, or a double-click, opens it.
  - **Focus return.** When Show details or a double-click opens the inspector, the opener is the graph with that quest focused. Closing the inspector returns focus to the graph and that quest. If the quest is no longer drawn, focus goes to the graph's first node in column-major order; with no graph, to the inspector toggle. The shell's `_setInspectorOpen` (`lib/ui/shell.dart:106-120`) always returns focus to the toggle today, so it gains an optional return target that Quests passes.
- **Rejected:** Drop the answer strip in Quests for about 70 px more graph height. The strip is the shell's constant (X7, the Answer First Rule), and an item picked by Ctrl K must stay visible in every area.
- **Reversal cost:** Medium.
- **Important:** yes (changes what users see).
- **Chosen by:** user (owner, item 195): "Keep it, like Map and Scanner". S1, the third area itself, is also the owner's choice.

### D2: Chains plus a standalone grid, edges confined to gutters

- **Choice:** Lay each trader view out by the algorithm in **Layout** below. Chains are connected groups drawn as layered columns, largest first. Quests with no edge go in a wrapping "Standalone" grid. Edges are cubic curves that stay inside the gaps between columns and pass through free slots when they skip a column, so no edge can cross a node.
- **Rejected:** One layered drawing of every quest. About half of every large trader's quests have no edge (Mechanic: 42 of 72). They would pile up in column 1, making the canvas about three times taller and the chains hard to find.
- **Reversal cost:** Medium. The layout module is self-contained, but the geometry tests and DESIGN.md X15 describe it.
- **Important:** yes (changes what users see).
- **Chosen by:** user (owner, item 195): "Chains, standalone quests in a grid".

### D3: Nodes show recorded state only

- **Choice:** A node shows the winning task-state register value: Unknown for no record or an explicit unset, Started, Finished or Failed. It never shows availability. "Unknown" matches change 2's rule that unknown is never shown as met. Settings already shows such a value as 'Unknown'; only its clear action is labelled 'Not started' (see Risks).
- **Rejected:** Mark quests available or locked from `evaluateTasks`. That pulls change 4's inputs (player level, loyalty, edition) into this change and puts a claim on every node before suggestions explain it.
- **Reversal cost:** Medium.
- **Important:** yes (binds M11's change split).
- **Chosen by:** user (owner, item 195): "Recorded state only".

### D4: One search for quests and reward items

- **Choice:** The area field lists two groups:
  - "Quests": name matches from the effective catalog, at most 8 shown.
  - "Quests that reward an item": items whose name or short name matches and that at least one quest rewards, at most 8 shown.
  - Each group ends with "More matches, keep typing" when it is cut.
  - Arrow keys move through both groups, and Enter picks.
  - Picking a quest sets its trader, selects it and scrolls to it. Picking an item sets the reward filter. Either clears the field.
  - The filter belongs to its mode, is shown as a chip, and is cleared by its ✕ or by picking a quest from search. A mode change keeps it with the old mode (View-state transitions). Ctrl F focuses the field while Quests is shown and Settings is not open.
  - The results list is bounded to the height left below the field, minus 16 px, and scrolls. Arrow keys scroll the active result into view.
- **Rejected:** Reward-item search only. Finding a quest by eye among 70 nodes is slow, and the quest checklist search in Settings is not on this screen.
- **Reversal cost:** Low.
- **Important:** yes (changes what users see).
- **Chosen by:** user (owner, item 195): "Quest names and reward items".

### D5: One area controller shared by the area and its inspector

- **Choice:** Add `QuestTreeController` (a `ChangeNotifier` in `lib/application/quest_tree_controller.dart`), created in `AppServices` beside `manualProgress`.
  - It owns the view state: the current trader per mode, the selected and focused quest, the reward filter, and the area state.
  - It holds the `QuestGraph` and `QuestRewardIndex` built from `manualProgress.progressCatalog`. It rebuilds them when that catalog object changes identity, and never otherwise.
  - The area screen and its inspector read it. The area screen attaches `manualProgress` while mounted, as the Map Quests section does.
- **Rejected:** Keep the state in the area widget's `State`. The inspector is a sibling subtree (`lib/ui/shell.dart:450-469`), so selection would have to be lifted anyway, and keeping it in the shell's state couples the shell to quest logic.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent.

### D6: Writes reuse the existing controller methods

- **Choice:** The menu's Mark items call `setTaskState(id, status)`, Clear calls `setTaskState(id, null)`, and Undo or Redo calls `undoOrRedo(target, ...)` with the event ID and action it showed (labelled "Undo last change" or "Redo last change" from `actionLabel`). Quests passes a write fence on every Mark or Clear and a `ShownChange` (which holds the fence) on every Undo or Redo (see **Write fence**).
  - Items are disabled while `disabledReason` is non-null, the target is pending, or the shown projection is not current (`projectionCurrent` is false).
  - Add `ManualProgressController.progressUnavailableReason`: the `disabledReason` except for the unknown-mode and not-yet-loaded cases. The area shows its warning banner from it.
  - Add the write fence: `activeCycleId`, `projectionCurrent`, an optional `fence` argument on `setTaskState`, an optional `shown` argument (`ShownChange`) on `undoOrRedo`, a `ProgressWriteOutcome` result (`written` carries the committed `ProgressScope`, `failed` a `WriteScope`, `dropped` nothing), and an optional `ProgressWriteFence` on `LocalProgressAccess.appendManual`, `undo` and `redo`. Callers that pass no fence, such as Settings, behave exactly as today.
- **Rejected:** A quest-tree write path or a new event kind. ADR-0046 makes local progress the only authority, and a second writer would split undo history between Settings and Quests. Also rejected: fencing on `ManualProgressController.scope`. That getter is the scope of the last read projection (`lib/application/manual_progress_controller.dart:103-104`) and lags a wipe change until the next read lands (`:526-549`, `:603-619`), so it cannot guard a write.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent.

### D7: Record the area in DESIGN.md, no ADR

- **Choice:** Add DESIGN.md extension X15, "Quests area", covering the layout, node anatomy and states, edge styles, the menu and the area states. Update X10, X11 and X12 ("Back to Map", "Back to Scanner" or "Back to Quests") for three areas. Record no ADR: the store, authority and failure seam are already ADR-0041, 0046 and 0053, and the rest is presentation.
- **Rejected:** An ADR for the area. It binds no contract or boundary beyond this module.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent.

### Mockup conventions confirmed by the owner

The owner answered "Yes" to keeping the mockup's other choices (item 195), so they are part of the design, not open points:
- A prerequisite from another trader is drawn in place as a dashed node naming its trader (spec: Prerequisites from other traders appear in place).
- A right-click, or the Menu key, opens the quest menu that sets the state by hand (spec: The quest menu sets a quest's state by hand).
- Banners explain the area states and unreadable progress inside the Quests area only (spec: Area states explain missing data, An invalid graph is an error only in Quests, Unreadable progress keeps the graph).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Where quests live | Third area after Map and Scanner | Map inspector tab or Settings page | High | yes | user |
| S2 | Node meaning | Recorded state only; availability in change 4 | Available and locked now | Medium | yes | user (owner, item 195) |
| S3 | Search scope | Quest names and reward items in one field | Reward items only | Low | yes | user (owner, item 195) |
| S4 | Map checklist | Stays in Map's inspector | Move it to Quests | Medium | no | agent |
| S5 | Goal counts | Per-quest tags only; counts in change 5 | Counts in the header | Low | no | agent |
| D1 | Area layout | Strip kept; chips and search; inspector holds details | No strip in Quests | Medium | yes | user (owner, item 195) |
| D2 | Graph shape | Chains plus standalone grid, gutter-confined curves | One layered drawing | Medium | yes | user (owner, item 195) |
| D3 | Node state | Recorded state only | Availability marks | Medium | yes | user (owner, item 195) |
| D4 | Search | Two result groups; item pick sets a filter | Item search only | Low | yes | user (owner, item 195) |
| D5 | State owner | `QuestTreeController` in AppServices | Widget state | Low | no | agent |
| D6 | Write path | Existing controller methods with a fence argument and an outcome, two getters, and a fence checked at admission and inside the write queue | New write path; fencing on the read scope | Low | no | agent |
| D7 | Durable record | DESIGN.md X15, no ADR | ADR | Low | no | agent |

## Assumptions

- **A1:** The menu opened by `MenuAnchor` is clamped to the window, not to the graph pane, so at full width it can open over the docked inspector. This was not checked in a running app. Nothing depends on it: the spec does not constrain menu placement.
- **A2:** Trader names for the geometry tests come from a constant id-to-name map in the test helper, because the frozen projections carry trader IDs only. This was not checked against live data. It affects only test text widths.
- **A3:** The fixture figures in this design (Mechanic's 72 local and 2 external quests, 42 of them without an edge; Ref's 18-quest chain; at most 4 dummy slots in any view of the three modes) were measured from `packages/blackgrid_progress/test/fixtures/quest_graph/regular_tasks.json`, `pve_tasks.json` and `pvp-season_tasks.json` with a throwaway script during design. They are not yet reproducible from the repository. The layout test reasserts the per-view dummy count and the external count, so the build proves or corrects them.
- **A4:** One trader's layout takes a few milliseconds. This was not measured. Nothing depends on it except the Mechanism Ledger's "no layout cache" call, which names the evidence that would reverse it.

## Carried constraints

- **C1:** Nodes never claim availability. A future availability mark must come from change 4's rules and must not reuse the state glyphs. Kind: deliberate gap. Destination: spec: specs/quest-tree/spec.md → Requirement: Nodes show the recorded quest state (its text carries both rules)
- **C12:** The answer strip stays above the Quests area; dropping it for graph height was rejected (D1). Kind: rejected alternative. Destination: spec: specs/workspace-shell/spec.md → Requirement: Answer precedes the workspace
- **C2:** Edges stay inside column gutters and free slots, so a node never has an edge through it. A new layout must keep the geometry invariant tests. Kind: invariant. Destination: spec: specs/quest-tree/spec.md → Requirement: Nodes and edges never overlap
- **C3:** Quests writes task state only through `ManualProgressController`. Kind: invariant. Destination: doc comment: lib/application/quest_tree_controller.dart QuestTreeController
- **C4:** An invalid graph blocks only the Quests area. Kind: invariant. Destination: spec: specs/quest-tree/spec.md → Requirement: An invalid graph is an error only in Quests
- **C6:** The Map inspector's Quests checklist stays in Map and is not replaced by the Quests area (S4). Kind: rejected alternative. Destination: doc comment: lib/ui/map_quests_section.dart QuestsSection
- **C7:** Kappa and Lightkeeper appear only as per-quest tags here. Aggregate goal counts and loyalty belong to change 5 (S5). Kind: deliberate gap. Destination: spec: specs/quest-tree/spec.md → Requirement: Inspector shows the selected quest
- **C8:** The Quests area's trader, selection, focus and reward filter are session-only and never persisted. Kind: invariant. Destination: doc comment: lib/application/quest_tree_controller.dart QuestTreeController
- **C9:** A Quests write is bound to the mode and active wipe it was shown for, checked when the write is admitted and again inside the write queue. A write whose scope changed appends nothing and shows no failure. Kind: invariant. Destination: spec: specs/manual-progress/spec.md → Requirement: A fenced entry writes only to the wipe it was shown for
- **C5:** The chain layout is a pure function of the trader view and node size. It does not read the pane width, progress or selection, and is deterministic for equal inputs. Kind: invariant. Destination: doc comment: lib/ui/quests/quest_tree_layout.dart layoutTraderQuests
- **C10:** The standalone grid is a pure function of the standalone IDs, node size, pane width and top offset, and is the only part a resize recomputes. Kind: invariant. Destination: doc comment: lib/ui/quests/quest_tree_layout.dart layoutStandaloneGrid
- **C11:** Layout work is bounded before it is allocated: a view whose gutter crossings exceed 2,000 (fewer than 4,000 drawn segments otherwise) is drawn as one grid with no edges. Kind: invariant. Destination: spec: specs/quest-tree/spec.md → Requirement: Oversized chains fall back to a grid

## Layout (normative)

The layout has two pure functions in `lib/ui/quests/quest_tree_layout.dart`, using `dart:ui` geometry only:
- `layoutTraderQuests(QuestViewInput view, {required Size node})` returns the chain layout (steps 1-8): node rectangles, edge geometry, the chains band and its size. It does not depend on the pane width.

`QuestViewInput` is an app-side value in the same file, built by `QuestTreeController` from the package's public API, so the package does not change:
- `localIds`: the view's quests in catalog order (catalog index from `ProgressCatalog.tasks`).
- `externalIds`: prerequisites drawn from other chips, in catalog order.
- `edges`: `(prerequisiteId, dependentId, statuses)` triples, at most one per ordered pair.

One normalisation builds every view, listed or Other, from one or more `forTrader` groups: a listed trader uses `forTrader(id)`; Other uses `forTrader(null)` plus `forTrader(x)` for every unlisted `x`.
- `localIds` is the union of the groups' local quests, sorted by catalog index.
- `edges` are merged per ordered pair (prerequisite, dependent). `QuestGraph` emits one edge per prerequisite row (`packages/blackgrid_progress/lib/src/quest_graph.dart:27-44`), so each merged edge keeps the list of its rows' status lists. The edge is dashed only if every row is dashed (Node and edge styles), and the inspector lists each row. A prerequisite in one raw group and its dependent in another become both local under Other, so the edge appears once.
- `externalIds` is the union of the groups' external prerequisites minus `localIds`, sorted by catalog index, not `QuestGraph`'s first-reference order (`:153-179`).
- The segment count in step 4 counts merged edges, so a repeated pair is counted once.
- `layoutStandaloneGrid(List<String> ids, {required Size node, required double paneWidth, required double top})` returns the grid (step 9).

The screen combines them into one `QuestTreeLayout` (node rectangles by quest ID, edges, section bands, canvas size). A resize reruns only the grid.

**Constants** (logical pixels):
- Node width `W` is 188. Node height `H` is the larger of 44 and the height of two lines of the node label style plus 16 of vertical padding, measured once per text scale by the widget and passed in.
- Row pitch `ROW` = `H + 12`. Gutter `GUT` = 64. Pad `PAD` = 16. Section label band `SEC` = 28. Gap between chains `CHAIN_GAP` = 28. Grid gap `GRID_GAP` = 12.

**Steps:**
1. **Nodes and edges of the view.** The nodes are the local tasks plus the external prerequisites. An edge runs from a prerequisite to the dependent, one per prerequisite record. If two records join the same pair, they are drawn as one edge, dashed only if every record is dashed (see Node and edge styles).
2. **Components.** Use union-find over the edges. A node with no edge is standalone. Each component with an edge is a chain.
3. **Layers per chain.** Each node's layer is its longest path from a source in that chain: a source is 0, and a dependent is 1 plus the largest layer among its prerequisites. Then move each source to the smallest layer among its dependents minus 1, so short side branches sit next to the quest they unlock.
4. **Segment budget.** Before allocating any slot, count the gutter crossings: `S = Σ span` over the view's merged edges, where `span` is the layer difference from step 3. An edge of span `k` draws `k` gutter curves and `k − 1` straight segments through dummy slots, so the drawn segments are at most `2S − E` < `2S`. This is O(E), and it bounds both dense views (many span-1 edges) and sparse long ones.
   - If `S` is at most `SEGMENT_CAP` = 2,000 gutter crossings (so fewer than 4,000 drawn segments and fewer than 2,000 dummy slots), add one dummy slot per skipped layer for each long edge, chained in order, and continue.
   - If `S` exceeds `SEGMENT_CAP`, stop the chain layout for this view. No slot or edge is allocated. Every node, local and external, goes into one grid (step 9) in catalog order, local quests first, under the band "All quests · N (links not drawn)", where N counts local and external nodes together. The pane shows the notice "Too many links to draw for <trader>. The unlock path is in the inspector." The header reads "L quests · X from other traders · links not drawn", where L counts local quests only and X external ones. This replaces the chains band, the Standalone band and the chain and standalone header counts for that view. Selection, the inspector path, search, the menu and keyboard order work as usual.
   - The work is then bounded: O(V+E) to layer and count, plus O(8·(V+2,000)·log(V+2,000)) for the sweeps and O(2,000) segments when drawn. The frozen fixtures need at most 4 dummy slots in any view (A3).
5. **Order within layers.**
   1. Start from a depth-first walk from the sources in catalog order, visiting dependents in catalog order.
   2. Then run 8 sweeps that alternate down and up. Each sweep sorts every layer by the mean position of its neighbours in the previous layer (down) or the next layer (up). Use a stable sort, and keep a node with no such neighbour at its current position.
6. **Rows.** Rows in a layer strictly increase in the final order.
   1. In each layer, from left to right, place each node at the larger of the row after its upper neighbour and the median row of its predecessors.
   2. Then, from right to left, align each node without predecessors to the median row of its successors, keeping rows strictly increasing.
   3. Run the pair once more.
7. **Coordinates.** `x = PAD + layer × (W + GUT)`, and `y = top + row × ROW`, where `top` is the chain's top. Chains are stacked biggest first (node count, ties by first quest in catalog order). The first chain starts after a `SEC` band labelled "Chains · N quests", and consecutive chains are `CHAIN_GAP` apart.
8. **Edges.**
   - An edge leaves the source's right edge at its vertical centre and enters the target's left edge at its vertical centre.
   - In each gutter it is one cubic curve whose control points are offset by `GUT/2` horizontally from its ends. By the convex hull property, the curve stays inside the gutter's x range.
   - Through a dummy slot it is a straight horizontal line at the slot's centre, across the slot's `W`.
   - The arrowhead is drawn at the target's side. Its 6 px length lies inside the gutter.
9. **Standalone grid.** Below the chains (after `CHAIN_GAP`, if any chain exists), a `SEC` band reads "Standalone · N quests (no prerequisite and nothing they unlock for this trader)". In the fallback of step 4 the same grid holds every node under "All quests · N (links not drawn)" instead.
   - The grid has `max(1, floor((paneWidth − 2·PAD + GRID_GAP) / (W + GRID_GAP)))` columns.
   - Quests are placed row-major in catalog order with `GRID_GAP` between nodes.
10. **Canvas size.** The canvas is as wide as the larger of the widest chain plus `PAD` and the grid width plus `2·PAD`, and as tall as the last row plus `PAD`. Only the grid depends on `paneWidth`, so a resize moves only the grid.

**Invariants the geometry tests assert**, per segment, never on a whole edge's bounds:
- No two node rectangles intersect.
- No section band intersects a node.
- Every cubic segment lies within one gutter's x range: its two endpoints sit on that gutter's column boundaries (step 8), and its two interior control points lie strictly inside the gutter. Gutters hold no nodes, so the curve cannot cross one.
- Every straight segment lies in a dummy slot. Its stroke band, the centre line ± half the stroke width, lies inside that slot's row band, and no node occupies that slot.
- Every arrowhead triangle lies inside the gutter before its target.
- Every edge runs from a lower to a higher layer x.
- The grid needs no horizontal scrolling at the pane width.
- A view over `SEGMENT_CAP` produces no edges and places every node in the grid under the "All quests" band.

The pure test includes a synthetic long edge with nodes in the rows directly above and below its dummy slot, which a whole-edge bounding box would wrongly reject.

## Node and edge styles

- **Node.** A node is a `W×H` Lifted Card with an 8 px radius. Its label uses the Ember control style (Geist 12.5, 600) with at most two lines and an ellipsis; a hover tooltip gives the full name. A 14 px state glyph is on the left:
  - **Unknown:** dashed circle; normal ink.
  - **Started:** half-filled circle.
  - **Finished:** filled check; Panel fill and receded ink.
  - **Failed:** ✕ in error ink and an error-line border.
- **External node.** An external node has a dashed border, the trader name above in the Ember label style (11.5) in tertiary ink, and the quest name on one line with an ellipsis. Its label row takes the second line.
- **Selected.** The accent-soft fill, an accent-line border, and a 3 px inset accent edge on the left. An external node keeps its dashed border in accent, and a failed node keeps its ✕ glyph. This is the only Ember fill in the area (One Lamp).
- **Path.** Nodes on the path get the accent-line border. Path edges are drawn in accent at 2 px.
- **Not saved.** A node whose last Quests write failed shows "Not saved" in error ink in place of its state word (Menu and inspector).
- **Dimming.** The composition rule:
  - While a quest is selected, the nodes and edges outside its displayed path dim: nodes to 32% opacity, edges to 45%.
  - While no quest is selected and a reward filter is active, the non-matching nodes and the edges not joining two matches dim the same way.
  - Reward badges show on every match whether or not a quest is selected.
  - Clearing the selection with a filter active returns to filter dimming. Clearing the filter with a quest selected keeps the path dimming.
- **Focus.** A 2 px focus outline at a 2 px offset (DESIGN.md focus rule).
- **Saving.** While pending, a node's state word reads "Saving…", and its menu state items are disabled.
- **Reward badge.** A matching quest gets one box-icon badge at the right, in neutral ink, never Ember.
  - The badge reads "×N", where N is the sum of the quantities of all that quest's grant rows for the item, start and finish together, when every row's quantity is known.
  - If any row's quantity is unknown, the badge reads "×?".
  - Its accessible label lists each row, for example "Rewards MS2000 marker: 1 on start, amount unknown on finish".
  - A quest counts as one match on its trader chip, however many rows it has.
- **Edge.** A normal edge is 1.5 px in secondary ink in both themes, with a filled 6 px arrowhead. Edges are the only dependency marks, so they never use the hairline colours.
  - An edge is dashed when its accepted statuses are known and do not include `complete`, that is active, failed, or both.
  - A list that includes `complete`, alone or with others, draws solid.
  - Unknown statuses, a null list or one holding only `unknown`, draw solid, and the inspector says "status not known".
- **Chips.** The current trader chip uses the raised fill with a strong-ink border and 600 weight, not Ember. The reward filter chip uses the raised fill with a strong hairline border, the box icon and a ✕. Its icon and ✕ tell it apart from the trader chips.

## Area states

`QuestAreaState` is a sealed type with five values: `noMode`, `loading`, `noData`, `invalid(String cause)` and `ready`. It is computed in this order:
1. The effective mode is unknown: `noMode`.
2. `progressCatalog` is null and the catalog status is `loading`: `loading`. This is a mode change, or a first load, with no snapshot for the mode yet.
3. `progressCatalog` is null otherwise, including a failed or missing catalog for the mode, or its task list is empty: `noData`. The catalog factory accepts an empty task list (`packages/blackgrid_progress/lib/src/progress_catalog.dart:189-221`), which would otherwise leave `ready` with no chip.

A same-mode refresh sets the status to `loading` but keeps the old snapshot (`lib/application/catalog_controller.dart:125-129`), so `progressCatalog` stays non-null and the area stays `ready` with the old graph until the new object arrives. Setting an unknown mode sets the status to `missing`, not `loading` (`:64-74`), which step 1 already covers.
4. Building the graph throws: `invalid`. The cause is plain words chosen by the exception's form: "Two quests share one ID.", "A quest needs a quest that isn't in this data." or "The prerequisite list loops back on itself.", followed by "Prices, item advice and quest progress are not affected. Refreshing item data may fix it."
5. Otherwise: `ready`.

The progress warning banner, "Progress can't be read for <mode>" with the reason, is independent of these states. It shows in `ready` whenever `progressUnavailableReason` is non-null.

**Progress read gate.** Quests shows a recorded value only while `ManualProgressController.projectionCurrent` is true. Otherwise every node, the inspector State line, every path row and every reward-match row show Unknown, and the state controls are disabled. This matters because a failed read sets `_readError` but keeps the old winners (`lib/application/manual_progress_controller.dart:617-634`), and `value`, `sourceLabel` and `actionLabel` read those winners (`:178-195`). The gate applies to Quests only; Settings is unchanged.

In `ready`, a trader whose view has no local quest shows "No quests from <trader> in <mode>".

**Trader source.** The chips come from `ProgressCatalog.traders`, in catalog order, for each listed trader with at least one quest. A final Other chip appears when any quest's `traderId` is null or not listed, which `QuestGraph` groups by its raw ID (`packages/blackgrid_progress/lib/src/quest_graph.dart:21-26`). When `traders` is null, every quest goes under Other.
- The Other view merges those groups: its local quests are the union, its edges are the union, and its external prerequisites are the union minus its own local quests.
- External nodes from an unlisted trader read "Other trader" and have no "Open in" action; a quest under Other is reached by the Other chip or by search.
- Every quest is under exactly one chip, so per-chip quest and match counts add up to the catalog and filter totals.

## Menu and inspector

**Menu.** The menu is an Ember Menu: at least 220 px wide, Lifted Card, 12 px radius, Float shadow, built like the map picker's `MenuAnchor` (`lib/ui/map_workspace.dart:599-605`). It holds, in order:
1. A header: the name, then the state word with " · " and the source label when the state is known.
2. Mark started, Mark finished, Mark failed, as radio items with a check on the current state.
3. Clear state, with the description "back to Unknown". It is disabled when the state is Unknown.
4. Undo last change or Redo last change, only when `actionLabel` is non-null.
5. A separator, then "Open in <trader>'s quests" for an external node whose trader is known, and Show details.
6. A footnote: "The game logs can change this later; the newest change wins." When disabled, the footnote is the disabled reason instead, or "Progress is updating." while `projectionCurrent` is false. When the last write failed, it is the failure message in error ink.

A right-click opens the menu at the pointer. The keyboard opens it at the node's bottom left. Escape closes it and returns focus to the graph with the same quest focused.

**Write fence.** The scope that matters for a write is the wipe the write will go to, not the wipe of the last read.
- `ManualProgressController.activeCycleId` is `_access.wipes[mode]?.cycleId`, the wipe a write would use now, or null when the mode has none.
- `projectionCurrent` is true when a read for the current mode and generation has landed with no read error, and that read's scope cycle equals `activeCycleId` (both null counts as equal). It is false between a wipe switch and the read that follows it.
- `ProgressWriteFence` (in `lib/application/local_progress_access.dart`) holds the mode, the expected cycle ID (null meaning "no wipe yet") and `bool Function() modeIsEffective`. The controller supplies that callback. It keeps a `_modeEpoch` counter that `_onMode` increments on every effective-mode change, records the epoch in the fence, and the callback returns `!_disposed && _modeEpoch == fence.modeEpoch`. Any mode switch after submission therefore invalidates the write, including a round trip PvP → PvE → PvP. Quests builds the fence from `mode`, `activeCycleId` and the epoch when the menu opens and when the inspector renders its controls.
- **Admission.** `setTaskState` and `undoOrRedo` with a fence return `ProgressWriteOutcome.dropped` without touching `_pending` or `_failures` unless `fence.modeIsEffective()`, `fence.cycleId == activeCycleId` and `projectionCurrent` hold, synchronously, before the write is queued. A Retry (below) is admitted without `projectionCurrent`, and only that check: the `disabledReason` guard still applies, so a Retry is refused while the mode is unavailable (`lib/application/manual_progress_controller.dart:116-128,488`). It skips `projectionCurrent` because it repeats an explicit value rather than acting on what is displayed, so a Retry for a just-created wipe is not lost while that wipe's first read is pending.
- **Inside the queue.** `appendManual(mode, target, value, {ProgressWriteFence? fence})`, `undo(..., {fence})` and `redo(..., {fence})` check, inside the serialised access queue and before any wipe lookup or creation, that `fence.modeIsEffective()` is true and the mode's active wipe ID equals `fence.cycleId`. Either mismatch fails with a new `ProgressScopeChanged` store failure and writes nothing. With `fence.cycleId` null, the first write creates the wipe only if the mode still has none.
- **Undo and Redo act on the shown record.** The signature is `undoOrRedo(ProgressTarget target, {ShownChange? shown})`. `ShownChange` holds the fence, the shown event ID and whether the shown action was Undo. Settings calls `undoOrRedo(target)` as today; Quests always passes `shown`. With `shown`, admission returns `dropped` unless `_winners[target]` still has that event ID and that action, and the access's `undo` or `redo` receives that event ID, whose existing store guards check it in the queue.
- **Failure kinds.** A changed winner fails in the queue as `ProgressUndoConflict`. A wipe or mode change fails first as `ProgressScopeChanged`. Every other store failure in append, undo or redo (`lib/application/task_log_progress_controller.dart:465-522`), such as `ProgressStorageFailure`, `ProgressUnavailable`, `ProgressBusy` or `ProgressStaleCursor` (`:129-145,331-348,395-407,490-502`), keeps its original type at the access boundary, maps to `FailureKind.storage`, and uses the existing `_failureMessage` text for its type, so a busy reason still reaches the player. The existing unavailability handling also stays: a `ProgressUnavailable` for the active wipe marks the mode unavailable (`:323-348`), so `disabledReason` disables the actions. With no fence, `_matchingWipe` keeps returning `ProgressUndoConflict` as today (`:377-392`).
- **The operation's own scope.** `ProgressFailure` (`lib/domain/local_progress_store.dart:20`) gains an optional `createdScope`. `appendManual` sets it only when this call created the wipe and the append then failed; `appendManual` creates and publishes the wipe before appending (`lib/application/task_log_progress_controller.dart:445-460`), so the case is real. No other operation sets it.
- **Write scope.** `WriteScope` (app-level, in `lib/application/local_progress_access.dart`) holds the mode, a nullable cycle ID and the mode epoch. It is not the ledger's `ProgressScope`, whose cycle ID is never null (`lib/domain/local_progress.dart:38-46`), so it can say "this mode, still no wipe".
- **Outcome.** `setTaskState` and `undoOrRedo` return `Future<ProgressWriteOutcome>`, a sealed type. `written` and `failed` carry the operation's scope; `dropped` carries none:
  - `written(ProgressScope scope)`: the committed event's scope. It is always reported as written, even when the scope differs from the submitted fence, as on a first write that created the wipe.
  - `failed(String message, WriteScope scope, FailureKind kind)`: `scope` always has the submitted mode and the submitted epoch. Its cycle ID is `createdScope`'s when this call created a wipe and the append then failed; otherwise it is the submitted cycle ID, which is null when a first write failed to create the wipe. `kind` is `conflict` or `storage`.
  - `dropped`: `ProgressScopeChanged`, or admission refused.
- **Who sees a failure.** Quests shows a failure only while its operation scope is current: the scope's epoch is the current mode epoch, its mode is the effective mode, and its cycle equals `activeCycleId` (both null counts as equal). A write that was already running in the store when the mode went PvP → PvE → PvP therefore shows nothing if it fails; a committed result is still `written`. Otherwise it is ignored, so an old-scope failure never appears in a new scope. The "Not saved" mark and the Retry fence both use the operation scope, never the active one. A first write that created W1 and failed is shown, and its Retry targets W1. A first write whose wipe creation failed is shown with a null cycle, and its Retry may create a wipe only if the mode still has none.
- **Shared failure state.** When a fenced write fails, `_perform` checks the failed outcome's `WriteScope` against the current state: its epoch (the submitted one) against the current mode epoch, its mode against the effective mode, and its cycle against `activeCycleId`. That cycle is `createdScope.cycleId` when this call created the wipe, otherwise the submitted cycle, the same scope Quests uses (Who sees a failure). A first write that created W1 and failed is therefore current and published. The admission and queue checks still use the original fence. If the scope no longer matches, the failure is stale: it is not written to `_failures` and triggers no conflict refresh, so neither Quests nor Settings shows it. The pending key is still released, and the access layer's own wipe-health handling (`lib/application/task_log_progress_controller.dart:323-348`) still runs. A current fenced failure, and every unfenced write, updates `_failures` exactly as today (`lib/application/manual_progress_controller.dart:488-514`).
- Callers that ignore the result, such as Settings, are unaffected.
- Five test fakes implement `appendManual`, `undo` and `redo` and must accept the new optional fence argument: `test/application/manual_progress_controller_test.dart`, `test/application/progress_authority_test.dart`, `test/application/support/fake_progress_access.dart`, `test/ui/map_quests_section_test.dart` and `test/ui/settings/settings_your_progress_test.dart`, plus any added for Quests.

**Menu scope.** The menu records its fence and the identity of the `progressCatalog` object when it opens. It closes without acting when either changes. A pick passes the recorded fence, so the controller rejects it if the wipe changed in between, even while the read is still in flight.

**Failure where the action was taken.** The menu and the inspector controls use the same path. `QuestTreeController` owns the "Not saved" marks: a map from (fence, quest ID) to the failed action and message, written only from the `ProgressWriteOutcome` of its own calls, never derived from `ManualProgressController.failure`. (That failure can clear on a successful read with no write, `lib/application/manual_progress_controller.dart:603-628`, earlier than the mark should.)
- **Mark or Clear returns `failed`.** The node shows "Not saved". A toast reads "Couldn't save <quest>: <message>", shown for 8 s (a DESIGN.md toast with an action). Its Retry repeats the same Mark or Clear with a fence built entirely from the outcome's operation scope: its mode, its epoch (the submitted one, never the current one) and its cycle (the submitted wipe, the wipe this operation created, or none). It is never rebuilt from the active scope. If that fence is stale when Retry is pressed, the controller drops it and the toast closes.
- **Undo or Redo returns `failed`.** The toast reads "Couldn't undo <quest>: <message>" or "Couldn't redo <quest>: <message>", with no Retry and no "Not saved" mark, for both kinds.
  - `conflict`: the winner changed. The controller refreshes on conflict (`lib/application/manual_progress_controller.dart:500-510`), so reopening the menu shows the actions for the new winner.
  - `storage`: a store read or write failed, with the store's own message. Nothing changed. The menu offers the same action again only while local progress is still usable; if the failure made the mode unavailable, the actions are disabled with `disabledReason`, as in Settings.
- **`dropped`.** Nothing is shown. The menu has already closed on the scope change.
- **Mark lifetime.** A mark clears on the next `written` outcome for that quest, on a Clear or Mark that succeeds, or when the fence changes (mode or wipe). A projection read does not clear it.
- The inspector State section shows the same mark and message as the node.

**Inspector, from top to bottom:**
1. The title in Literata Title, then the trader. For an external quest, an "Open in <trader>'s quests" button follows.
2. Tags: "Kappa: required", "Kappa: not required" or a dashed "Kappa: not checked", and the same for Lightkeeper.
3. State: the glyph and word with the source label, a Started, Finished and Failed segmented control, Clear, Undo or Redo, and the footnote.
4. Unlock path: the full known path from `unlockPath`, across all traders, under the header "N known quests before this one". There is no "not finished" count, because an edge can accept active or failed instead of finished.
   - Rows come in unlock order, with the trader name on each row from another trader.
   - Each row shows the quest's recorded state glyph and word (subject to the read gate) and what the path needs from it: "needed finished", "needed active", "needed failed", statuses joined with "or", or "status not known", taken from the accepted statuses of its edges to later path members or the target. When those edges disagree, each is listed with the quest that needs it, for example "Loyalty Buyout needs it failed; Out of Curiosity needs it active". It never claims the requirement is met.
   - A row not drawn in the current view, because it is an earlier prerequisite of an external quest, carries "in <trader>'s quests" and opens there on click.
   - When `uncheckedTaskIds` is not empty, a dashed note follows: "Prerequisites not known for: <names>". It names the target itself when its own list is unknown.
   - With an empty known path, it reads "Nothing; this quest has no prerequisite" only when the target's list is known. Otherwise it reads "This quest's prerequisites are not known."
   - The graph marks only the path members drawn in the current view (see Dimming).
5. Unlocks: rows "needs it finished", "needs it active", "needs it failed", "needs it finished or failed" (statuses joined with "or"), or "status not known". With no dependent it reads "Nothing".
6. Rewards: "On start" and "On finish" lists of item name and ×quantity. A missing quantity reads "amount unknown", an item missing from item data reads "Item not in item data", and an unknown phase reads "Start rewards are not known" or "Finish rewards are not known". An empty known list reads "None".

The Rewards section ends the selected quest's sections. Kappa and Lightkeeper show only as the tags in item 2: no goal counts and no loyalty (change 5).

With a reward filter and no selection, the inspector lists the matches by trader in chip order, each with its glyph, name, phase and quantity, and the note "Start rewards come when the quest is accepted, finish rewards when it is handed in. Stock unlocks are not counted." With neither, it reads "No quest selected" with a short hint.

## Keyboard and focus

- **Graph.** The graph is one `Focus` with a focused quest. Gaining focus with no focused quest focuses the first node in column-major order (below). A remembered focus is kept for the session, so a traversal proof starts with Home.
- **Arrow keys.** Columns are the distinct node x positions across the whole canvas, chains and grid alike. Column-major order sorts every node by (x, y), which is a total order over all nodes.
  - Down: the next node in column-major order. Up: the previous one. From the bottom of a column, Down goes to the top of the next column, so Down alone reaches every node.
  - Right: the dependent whose centre is nearest vertically. With no dependent, the node in the next column to the right whose centre is nearest vertically.
  - Left: the prerequisite whose centre is nearest vertically. With no prerequisite, the nearest node in the previous column.
  - Home and End: the first and last node in column-major order.
  - With no candidate, focus does not move.
  - The graph handles arrow keys and they do not scroll it. Moving focus scrolls the focused node into view with a 24 px margin.
- **Enter, Space, menu.** Enter or Space selects. The Menu key or Shift F10 selects and opens the menu, with focus on its first enabled item. Up and Down move between items, Enter or Space picks, and Escape closes it.
- **Search results.** With the field focused, Down and Up move the active result across both groups, Enter picks it, and Escape clears the field. The list scrolls the active result into view.
- **Escape.** Escape with a selection clears it and is handled. With no selection it is not handled, so the shell's Escape (inspector or Settings) still works.
- **Trader chips.** The chips are one `FocusTraversalGroup` with a single tab stop on the current chip. Left and Right move between chips and Enter picks.
- **Ctrl F.** The shell binds Ctrl F to focus the area search only when `selected == 2` and the Settings page is not open, because `selected` stays 2 behind Settings (`lib/ui/shell.dart:127-139,245-264`).
- **Semantics.** Each node is a selected-aware button labelled "<name>, <trader, for external>, <state word>".

## Test map

Each invariant is proved at the cheapest layer that proves it completely (AGENTS.md). Every test runs offline, with no sleeps, timing asserts or retries; clocks are injected.

| Requirement (quest-tree unless named) | Layer and file | What proves it |
|---|---|---|
| Quests area shows one trader's quests; Every quest is under one trader chip | Controller: `test/application/quest_tree_controller_test.dart` | Chip order, counts, default trader, and the Other chip collecting null and unlisted trader IDs with their edges; search to an Other quest opens Other; reward chip counts add up to the filter total with an unlisted trader. Over small synthetic catalogs |
| Quests view state is kept per mode (View-state transitions) | Controller: `quest_tree_controller_test.dart` | Every row of the View-state transitions table, including a PvP to PvE to PvP round trip, a wipe change, a refresh that moves the selected quest to another trader, and a catalog that disappears and returns |
| Trader graph separates chains from standalone quests; Oversized chains fall back to a grid | Pure: `test/ui/quests/quest_tree_layout_test.dart` | Layers increase along every edge, chain order, grid membership and column count, over synthetic views and every fixture view. Per-view dummy and external counts for every fixture view (A3). A sparse synthetic chain needing more than 2,000 slots with fewer than 200 edges, and a dense two-layer view with no dummy slot but more than 2,000 edges, each fall back to one grid with no edges. The Other merge: a prerequisite between two raw-ID groups is local at both ends, its edge appears once, and catalog order holds. A repeated pair with different statuses in a listed view: one edge, counted once, dashed only if both rows are, both rows in the inspector. External IDs in catalog order. A dense fallback with external nodes: band N includes them, header L excludes them. Widget: the fallback notice, band label and header counts |
| Nodes and edges never overlap | Pure: `quest_tree_layout_test.dart` over every trader of the three frozen modes. Widget: `test/ui/quests/quest_tree_geometry_test.dart` with `loadRealFonts()` at 960×720 and 1660×870 inside the real shell | Pure: the per-segment invariants (Layout), including the long edge between occupied rows. Widget: node `RenderBox` rects, each label's `RenderParagraph` painted bounds inside its node, section bands, and each painted segment checked per segment as in Layout, with the actual stroke width and arrowhead triangle. The fixture helper passes no name dictionary (`packages/blackgrid_progress/test/support/quest_graph_fixture.dart:17-23`), so the geometry test also draws a synthetic view with a long naturally spaced name that wraps to two lines and ellipsises, and an external node with a trader label and a reward badge |
| Prerequisites from other traders appear in place | Pure plus widget: `test/ui/quests/quests_screen_test.dart` | External nodes in the view and not counted. "Open in" switches trader, selects and scrolls. Unknown trader label |
| Selecting a quest traces its unlock path | Controller plus widget | Displayed path members marked, the rest dimmed, Escape and canvas clicks clear, a refresh that removes the quest clears it |
| Nodes show the recorded quest state | Widget over a real `ManualProgressController` on an in-memory store | Four glyphs, and an unset record shows Unknown |
| Unreadable progress keeps the graph | Controller plus widget over a fake access whose reads can be failed and held | Three separate cases, each from Finished through a failed read and back: (1) a selected quest's node and inspector State line; (2) a selected quest's unlock-path rows; (3) the reward-only inspector, no quest selected, its match rows. Each shows Unknown and the banner while failing, and Finished after the good read |
| Search finds quests and reward items; Search results work by keyboard | Controller: grouping, 8 and 8 caps and the hint. Widget: Down and Enter pick across both groups, the field clears, Ctrl F only in Quests, answer strip unchanged; at 960×720 the list fits the window and Down reaches its last result | |
| Reward filter marks the quests that reward an item | Controller: the badge sum and "×?", per-trader counts, the composition rule, pruning on refresh. Widget: chip, badges, scroll to the first match | |
| The quest menu sets a quest's state by hand | Widget over a real in-memory store: right-click, Menu key and Shift F10 open it with focus on the first item; Down and Enter pick Mark finished and append the record; disabled reasons; Mark or Clear failure shows the mark and a toast with Retry; Undo conflict shows a toast without Retry or mark; Escape returns focus; scope change closes the menu | |
| Write fence (manual-progress delta) | Controller: `test/application/manual_progress_controller_test.dart` over the real `TaskLogProgressController` on an in-memory store whose append or read can be held by a `Completer`, never a fake that implements the guard | (1) Hold the read, switch the same mode's wipe, then submit Mark from a stale fence, Retry from a stale toast and an inspector pick: nothing appended to either wipe, no failure recorded. (2) Hold the queue behind an earlier append, admit a fenced PvP Mark, switch the effective mode to PvE without touching the PvP wipe, release: nothing appended, `dropped`; the same with PvP → PvE → PvP before release. (3) The same with a fenced Undo and Redo. (4) Change the winner after the control rendered and before its callback: `dropped`; change it while queued: `failed` as `conflict`; a store error in undo: `failed` as `storage` with the store's message, the action offered again; a `ProgressBusy` in undo: `failed` as `storage` with the busy reason text, not a generic error; a `ProgressUnavailable` for the active wipe: `failed` as `storage`, actions disabled with the reason; a visible Undo never runs Redo; Settings' `undoOrRedo(target)` unchanged. (5) First write with no wipe succeeds: `written` with the new wipe's scope. (6) First write creates W1 and the append fails with a recoverable storage error: `failed` with scope W1 is shown, and `failure(target)` reports it while W1's first read is held. Hold W1's first read, press Retry: it is admitted (not `dropped`) while the read is held; release the read: exactly one append lands, in W1. After an unrelated wipe switch the Retry drops. If the append instead fails with `ProgressUnavailable` for W1, Retry is refused by `disabledReason`. (6b) First write whose wipe creation fails: `failed` with a null cycle; mode still has no wipe; Retry creates one wipe and appends once. (6c) Hold an append inside the store, switch PvP → PvE → PvP, fail the append: nothing shown in Quests, no `_failures` entry for that target (so Settings shows nothing), the pending key released, and a Retry built from it drops; the same with a successful append: `written`. (7) An old-scope failure completing after an unrelated switch is not shown. (8) Without a fence, Settings' behaviour is unchanged |
| Manual states persist and the newest change wins | Controller: `test/application/quest_state_persistence_test.dart` over a file-backed `BlackgridDatabase` in a temp directory, closed and reopened as in `test/data/local_progress_store_test.dart:104-124` | Set started, reopen, read Started "Set by hand"; append a later log record, read Failed "From game logs"; an older log record loses |
| Inspector shows the selected quest; Unlock path rows show the status each quest needs | Widget | Every section, the unknown flag, phase and quantity wordings, "Item not in item data", the unchecked-prerequisite note. A synthetic path where one prerequisite is needed active by one path quest and failed by another: its row names both quests with their statuses, and no unfinished count appears |
| Area states explain missing data, invalid graph, unreadable progress | Controller: the state order from synthetic catalogs, an empty task list (`noData`) and a cyclic catalog. Widget: a refresh that changes the chain height moves the grid (memo key includes `top`). Widget: the wording, the Settings action target, Map unaffected by an invalid graph | |
| Keyboard reaches every quest and action; Quest menu and labels work without a pointer | Pure: column-major order and neighbour picks over a multicolumn standalone-only grid and a branching graph. Widget: Home, then Down repeatedly, visits every node once; the menu opened by Shift F10 picks an action by keyboard; labels for semantics | |
| workspace-shell and settings-page deltas | Widget: `test/ui/shell_quests_test.dart` | The three segments at 960 and 1660, areas stay mounted, the inspector content per area, "Back to Quests", the selection continuity across all three areas. At 960×720: Shift F10 on a quest, Show details by keyboard, Escape closes the inspector and focus returns to that quest. Ctrl F does nothing while Settings is open over Quests |

Only the owner can check that the tree matches their in-game quest state, so the two-trader check stays open under the M11 exit criteria in `openspec/roadmap.md`. Path and reward correctness against the data are proved by the fixture tests above.

## Diagrams (FULL)

T1: Components and the data each one reads.

```mermaid
flowchart LR
    catalog[CatalogController] --> mpc[ManualProgressController]
    store[(Local progress ledger)]
    mpc -->|progressCatalog, values| qtc[QuestTreeController]
    catalog -->|status, item names| qtc
    qtc -->|QuestViewInput| layout[layoutTraderQuests]
    qtc --> area[QuestsScreen]
    qtc --> insp[QuestInspector]
    area -->|setTaskState + fence, undoOrRedo + shown| mpc
    insp -->|setTaskState + fence, undoOrRedo + shown| mpc
    mpc -->|appendManual, undo, redo + fence| access[LocalProgressAccess]
    access -.->|result + createdScope| mpc
    access <--> store
    shell[Shell area switch] --> area
    shell --> insp
```

T2: Area state.

```mermaid
stateDiagram-v2
    [*] --> noMode
    noMode --> loading: mode chosen
    loading --> noData: catalog without tasks
    loading --> invalid: graph throws
    loading --> ready: graph built
    ready --> loading: mode change, no snapshot yet
    ready --> ready: same-mode refresh keeps the old graph
    invalid --> ready: refresh brings a valid catalog
    noData --> ready: refresh brings tasks
    ready --> invalid: refresh brings a cycle
```

T3: A stale pick racing a same-mode wipe change.

```mermaid
sequenceDiagram
    participant U as Player
    participant A as QuestsScreen
    participant M as ManualProgressController
    participant P as LocalProgressAccess
    U->>A: open menu (fence: PvP, wipe W1)
    P-->>M: wipe switched to W2, revision bump
    M->>P: readCurrent (held)
    M-->>A: notify: activeCycleId W2, projectionCurrent false
    A->>A: fence changed, menu closes
    U->>A: Retry on an old toast (fence W1)
    A->>M: setTaskState(id, finished, fence W1)
    M-->>A: dropped (admission: W1 != W2)
    Note over P: nothing appended to W1 or W2
    P-->>M: read lands (W2)
    M-->>A: notify: projectionCurrent true, values of W2
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Quest graph and reward index | `QuestTreeController` | While the same `progressCatalog` object is current | Rebuilt when the catalog object changes identity; dropped on a mode change | The mode catalog |
| Rewarded item set (search) | `QuestTreeController` | Same as the index | Same | Catalog task reward lists |
| Current trader per mode | `QuestTreeController` | Shell session | Falls back to the first chip if the trader is absent after a rebuild | Session memory only |
| Selected quest, focused quest | `QuestTreeController` | Shell session, kept per mode | View-state transitions | Session memory only |
| Reward filter | `QuestTreeController` | Shell session, kept per mode | View-state transitions | Session memory only |
| "Not saved" marks | `QuestTreeController` | Until a successful write of that quest or a fence change | Written only from its own write outcomes | Session memory only |
| Write fence | Built by Quests from `ManualProgressController.mode` and `activeCycleId` | Per menu, inspector render or toast | Compared at admission and in the queue | `LocalProgressAccess.wipes` |
| Chain layout | `QuestsScreen` state, memoised on (view identity, node size) | Until either key changes | Recomputed synchronously | Derived |
| Grid layout | `QuestsScreen` state, memoised on (grid IDs, node size, pane width, top) | Until any key changes; a refresh that changes the chain height changes `top` | Recomputed synchronously | Derived |
| Menu open state | `MenuController` in the node's menu anchor | While open | Closed on Escape, a pick, or a rebuild that removes the node | UI only |
| Task-state values, pending, failures | `ManualProgressController` (existing) | As today, except that a stale fenced failure is not published (Write fence, Shared failure state) | As today | The ledger (ADR-0041) |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Graph build | `FormatException` | A refresh with valid data rebuilds | Yes | Player: the error banner in Quests only |
| Mark or Clear append | `failed(message)` | Retry on the toast, or the menu again | Yes: a retry appends a new record under the same fence, and the newest wins (ADR-0041) | Player: "Not saved" on the node and in the inspector, and the toast |
| Undo or Redo | `conflict`: the winner changed; or `storage`: a store error, message and type kept | Conflict: the refresh shows the new winner's actions. Storage: the menu offers the action again while progress is usable, else disables it with the reason | No toast Retry | Player: the toast, without Retry |
| Stale write after a wipe or mode change | `dropped` at admission, or `ProgressScopeChanged` in the queue | None needed; nothing was written | n/a | Nobody: the menu already closed, and nothing was appended |
| First write created a wipe, then the append failed | `failed` whose scope is the created wipe (`ProgressFailure.createdScope`) | Retry in the created wipe only, admitted while its first read is pending when the failure left the mode usable (a `ProgressUnavailable` disables it with the reason); it runs in the shared queue after that read | Yes | Player: the mark and the toast |
| First write failed to create the wipe | `failed` whose scope has a null cycle | Retry creates a wipe only if the mode still has none | Yes | Player: the mark and the toast |
| Progress read | A read fails, or the read scope lags the active wipe | Existing reload paths | Yes | Player: the warning banner when unreadable; states show Unknown through the read gate either way |
| Catalog missing or stale | `noData`, or the old snapshot | Settings, Item and map data | Yes | Player: the pane message and its action |
| Layout of huge input | More than `SEGMENT_CAP` gutter crossings | The view is drawn as one grid with no edges | n/a | Player: the "Too many links to draw" notice |
| Unknown trader or item | A quest's trader ID is null or not in `ProgressCatalog.traders`, or an item is missing | The quest goes under the Other chip; labels fall back to "Other trader" or "Item not in item data" | n/a | Player: the label |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Nodes per view | Local quests plus external prerequisites (Mechanic, the largest regular view: 72 local, 2 external) | All drawn as widgets; no virtualisation | None | 10x (≈800 nodes) is still fine for a positioned stack. At 100x, switch to a painted layer with hit-testing (ledger) |
| Layout work | S, the gutter crossings (Σ span over merged edges), is counted in O(E) before anything is allocated, and capped at `SEGMENT_CAP` = 2,000; drawn segments are then fewer than 2S. Under the cap: O(V+E) plus O(8·(V+S)·log(V+S)) for the sweeps | Over the cap no slot or edge is allocated: the view is one grid with no edges (Layout step 4). A dense two-layer view with 160,000 edges and no dummy slot falls back the same way. Chain layout reruns only when the view or node size changes; a resize reruns only the grid, O(standalone count) | None; synchronous | The fixtures need at most 4 slots per view (A3). Even a sparse 100-node chain needing 4,753 slots, or a dense 800-node view, costs only the O(E) count before falling back |
| Search results | 8 quests and 8 items shown; quest matching reuses the 50-cap scan | "More matches, keep typing" hint | None | The scan is O(tasks) per keystroke, like the existing search |
| Reward index and item set | O(tasks + reward rows) per catalog | Built once per catalog object | None | Linear |
| In-flight writes | One per target, as the controller already allows | Items disabled while pending | The controller's existing behaviour | Unchanged |

## Flow & State Gaps (FULL)

- **Write during a mode change.** A fenced Quests write still queued when the mode changes is dropped in the queue, even if the mode changes back before it runs (mode epoch, Write fence). An unfenced write, such as from Settings, finishes against its submitting mode as today. The view has moved to the new mode and never shows the old mode's pending state.
- **Catalog refresh, mode change, wipe change, trader switch.** See View-state transitions below. A same-mode refresh keeps the old graph on screen until the new catalog object arrives (Area states).
- **Trader switch with a reward filter.** The pane scrolls to the first match in the new trader. With no match in that trader, it does not scroll, and the header reads "No quests from <trader> reward <item>".

**View-state transitions.** `QuestTreeController` keeps one view state per mode: current trader, selected quest, focused quest and reward filter. "Drawn" means a local or external node of the current trader's view. Pruning runs when a new catalog object arrives for the mode:
- the trader falls back to the first chip if its chip is gone;
- the selection and focus clear if the quest is no longer drawn in the current trader's view;
- the filter clears if no quest rewards the item any more.

| Event | Trader | Selection and focus | Filter | Open menu |
|---|---|---|---|---|
| Trader chip picked | The picked one | Kept if the quest is drawn in the new view, else cleared; focus goes to the selection or the first node | Kept. With a filter, the pane scrolls to the first match, else to a kept selection | Closes |
| "Open in <trader>'s quests" | That trader | That quest, selected and focused | Kept | Closes |
| Quest picked from search | The quest's trader (Other for null or unlisted) | That quest, selected and focused | Cleared | Closes |
| Item picked from search | Unchanged | Unchanged; the inspector keeps showing a selected quest and is not opened | Set to the item; the pane scrolls to the first match | Closes |
| Mode change | The new mode's remembered state, pruned against its catalog when one is present | Same | Same | Closes |
| Return to a mode (round trip) | Restored, then pruned | Restored, then pruned | Restored, then pruned | n/a |
| Active-wipe change, same mode | Kept | Kept | Kept | Closes (fence change) |
| Same-mode refresh, new catalog object | Pruned | Pruned; a selected quest moved to another trader clears | Pruned | Closes (catalog identity) |
| Catalog absent (`loading` or `noData`) | Kept, not shown | Kept, not shown | Kept, not shown | Closes |
| Escape or empty-canvas click | Unchanged | Selection cleared; focus kept | Kept | n/a |
| Filter chip ✕ | Unchanged | Unchanged | Cleared | n/a |

Dimming always follows the composition rule (Node and edge styles): path dimming while a quest is selected, filter dimming while only a filter is active, none otherwise.
- **Log record arriving while the menu is open.** In the same fence the header and check update on the next notify. A pick then writes a new record, which wins as the newest. Undo or Redo is offered only while the shown winner is manual.
- **Double pick.** The second pick is disabled while pending.
- **Restart.** Nothing in the view is persisted. Values come back from the ledger. On first show after a restart, the current trader is the first chip.
- **Inspector closed at 960 px.** Selection still highlights the path, so the inspector content is not required to act.
- **Settings open.** The areas stay mounted. "Back to Quests" restores the area exactly, because the controller holds the state.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Memoised graph per catalog object | Yes | Rebuilding on every notify would rerun the cycle check per frame | None |
| Pure, deterministic layout module | Yes | The geometry invariants need a cheap test layer without widgets | None |
| Layout cache across traders | No | One trader's layout is milliseconds; recomputed on switch | A frame-time trace showing jank on trader switch |
| Virtualised node rendering | No | At most about 80 nodes per view | A view of several hundred nodes |
| Menu clamped to the graph pane | No | Flutter clamps to the overlay; spec does not need more (A1) | Owner feedback that the menu covers the inspector awkwardly |
| Optimistic state display | No | Pending shows "Saving…" and the ledger is local and fast | A measured write latency the player notices |
| Pan and zoom canvas | No | Two-axis scroll and keyboard focus cover reach; zoom adds gestures to test | Owner asks for an overview zoom |

## Risks / Trade-offs

- [Settings labels its clear action 'Not started' while both Settings and Quests show the cleared value as 'Unknown'; Quests calls the action 'Clear state'.] → Accepted for this change. Changing the Settings action label touches another spec. Raise it at the M11 close with the owner check.
- [Long chains (Ref has a chain of 18 quests) need horizontal scrolling at 960 px.] → Keyboard focus and search scroll the node into view, and the inspector's path list gives the non-spatial view (DESIGN.md: pair every spatial view with a non-spatial one).
- [Barycentre ordering can leave some crossings.] → Crossings between edges are allowed. Only node and edge overlap is forbidden, and that holds by construction.
- [Large text scale makes nodes taller.] → Node height is measured, so the invariants still hold. The tests run at scale 1.0 only.

## ADRs

- **In force, constraining this change:**
  - ADR-0039: the accent means selected.
  - ADR-0041: the event ledger, and newest wins.
  - ADR-0046: local progress is the only authority.
  - ADR-0053: quest planning derives from a mode catalog, and an invalid graph fails only at the planning seam.
- **To record:** none (D7). DESIGN.md X15 is written in task group 6.

## Open Questions

None.
