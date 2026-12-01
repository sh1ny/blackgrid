# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Normalizer, portable catalog/rules, existing progress projection, and a new view inside the mounted Quests screen (`lib/data/catalog_normalizer.dart:470-477`, `lib/ui/shell.dart:432-452`). |
| T2 State | Yes | Extends the cached catalog and reads the controller's loading, current and unavailable projection states (`packages/targrid_progress/lib/src/progress_catalog.dart:233-254`, `lib/application/manual_progress_controller.dart:175-181,202-240`). |
| T3 Concurrency | Yes | No new async work; the pane has to remain correct across existing catalog and progress-read completions in either order (`lib/application/manual_progress_controller.dart:696-745,774-810`). |
| T4 Boundaries | Yes | Adds optional requirements to the stored catalog and changes the portable evaluator's unset-loyalty rule (`packages/targrid_progress/lib/src/progress_catalog.dart:148-175`, `packages/targrid_progress/lib/src/task_rules.dart:78-119`). |
| T5 Volume | Yes | Quest scans and trader rows grow with the mode dataset (`packages/targrid_progress/lib/src/progress_catalog.dart:257-264`). |
| T6 Risk | No | The view has no writer; the existing Settings flow still validates a listed level and appends the same integer register (`lib/application/manual_progress_controller.dart:340-362`, `lib/domain/local_progress.dart:415-426`). No change to advice, payments or recoverability. |

TIER: FULL

## Context

- See [proposal](proposal.md) for scope and owner choices. The raw trader data already reaches `parseProgressCatalog` in the item snapshot normalizer (`lib/data/catalog_normalizer.dart:470-477`). The parser validates a trader's level list, then retains just the numbers and rejects values below 1 (`packages/targrid_progress/lib/src/parse_progress_catalog.dart:229-257`). The committed trader source has 42 zero-commerce rows, including Fence 0, 1 and 2, and Prapor's level-2 requirements 6 and 0.7 (`assets/maps/versions/61e9616110fc14be4f9381a2270bdcb8f7b0229fbec9faaff91e25ba2ac4c2d8/evidence/quests/traders.json:1`).
- Catalog version 1 stores optional traders, and their `levels` are optional integer lists (`packages/targrid_progress/lib/src/progress_catalog.dart:138-175,233-254,275-282`). A malformed progress block does not discard an otherwise usable item snapshot (`lib/domain/catalog.dart:539-554`).
- Settings derives its loyalty choices and accepted values from that list and calls the existing setter (`lib/ui/settings/your_progress_panel.dart:132-156`, `lib/application/manual_progress_controller.dart:340-362`). The ledger accepts zero as a loyalty integer, separately from explicit unset (`lib/domain/local_progress.dart:419-426`). The quest gate already compares a recorded integer exactly; only its shortcut for absent loyalty hardcodes 1. Task-level reputation is already unchecked, and this gate reads no commerce (`packages/targrid_progress/lib/src/task_rules.dart:78-119`).
- The portable evaluator feeds `QuestGraph.suggest` (`packages/targrid_progress/lib/src/quest_graph.dart:138-158`). The app's tree and inspector show recorded states, not the evaluator's locks (`lib/application/quest_tree_controller.dart:378-384`, `lib/ui/quests/quest_inspector.dart:48-98`). The unset-loyalty change is a portable-contract change with no in-app lock display in this milestone.
- Catalog flag counts already distinguish true, false and unknown independently of the graph (`packages/targrid_progress/lib/src/quest_catalog_queries.dart:41-88`). Source comparisons for both flags already cover the three frozen modes (`packages/targrid_progress/test/quest_rewards_and_flags_test.dart:102-140`, `packages/targrid_progress/test/support/quest_graph_fixture.dart:8`). The tree reads a recorded quest state only from the current wipe projection (`lib/application/quest_tree_controller.dart:378-384`). The same controller distinguishes loading, absent and invalid graph input; graph failure does not invalidate the original catalog (`lib/application/quest_tree_controller.dart:499-519,537-562`).
- X15 and the approved Tree design supply the visual patterns (`DESIGN.md:606-618`, `openspec/changes/archive/2026-11-30-add-quest-tree/design.md:53-64`). The tree's Panel and wrap are already in the screen; the inspector supplies a vertical scroll, text sections and the segmented control (`lib/ui/quests/quests_screen.dart:376-388,455-479`, `lib/ui/quests/quest_inspector.dart:27-34,72-88,297-328`). Shell focus restoration goes through the mounted screen (`lib/ui/shell.dart:128-135,214-218,443-452`); the existing layout harness loads real fonts at 960×720 and 1660×870 (`test/ui/quests/quest_tree_geometry_test.dart:18,34-40,74-76`).

## Decisions

### D1: Extend the existing catalog and keep level 0

- **Choice:** Keep the existing ordered integer `levels` field and store an optional sparse per-level requirements object beside it. Key each row by a listed level number. Only retain nonnegative whole player level and commerce and finite standing; each missing or invalid wire fact remains unknown without discarding its siblings. A stored row with the wrong type remains a damaged block under ADR-0042. A legacy snapshot without requirement rows restores its level numbers with unknown thresholds. Admit nonnegative distinct loyalty levels through the current parser and Settings register path. In the unset quest gate, use the lowest known catalog level for lower bounds, or the nonnegative floor zero when the level list is unknown. Recorded zero uses the same comparison path as any other existing value; upper/equality bounds, standing, and state and dialogue precedence do not change.
- **Stored row validation:** The optional object uses canonical decimal JSON keys for listed level numbers. A non-integer, noncanonical or unlisted key is a damaged stored progress block, like a wrong-typed row; it does not affect item data.
- **Rejected:** A cache schema bump or a separate requirements feed loses useful offline caches or duplicates an existing download. Treating every trader as starting at one gives a false pass for Fence. Treating all traders as starting at zero even when the catalog establishes level 1 adds needless unchecked locks.
- **Reversal cost:** Medium; the additive snapshot and gating behavior are shared contracts.
- **Important:** yes — the compatibility behavior and the zero-rank/gate change bind callers of the portable evaluator and the stored catalog format.
- **Chosen by:** user (S2 and S4); the additive codec follows ADR-0042.

### D2: Derive goals and loyalty beside existing planning queries

- **Choice:** Add pure Dart projections over the catalog. Share the existing catalog-flag aggregation; add finished progress separately from the required/unchecked totals. Only check for a finish if one of the flags is true, checking each task at most once. Use one explicit missing-progress branch rather than an empty snapshot when loading or unreadable. A pure per-trader query picks the next listed level only after finding a valid recorded level; distinguish unknown current level from the last listed level. Expose only player-level and standing needs for that target, with no commerce or observed standing in this result. The application supplies read-only winners from the existing current projection. Do not construct a graph or calculate task availability to build the pane.
- **Rejected:** Count `done` availability results; they can include terminal failures. Reading the store from a second controller adds another projection that could show another wipe.
- **Reversal cost:** Low; there is no stored result or new writer.
- **Important:** yes — what counts toward a goal and what can verify next-level progress are visible product rules.
- **Chosen by:** user (S1 and S2).

### D3: Add a plain pane under the existing Quests toolbar pattern

- **Choice:** Use the existing segmented control pattern for Tree/Progress. Keep Tree mounted with focus excluded and its trader chips, search and reward filter hidden while Progress is shown. Ctrl F and the inspector's existing quest-opening actions (`lib/ui/quests/quest_inspector.dart:59,169,198,226`) return to Tree before performing their action. Keep the inspector's layout and contents. Progress uses the existing Quests Panel, vertical scrolling, and inspector text patterns: Kappa, Lightkeeper, then trader loyalty in catalog order. Use the same multi-level eligibility as the Settings picker; distinguish unavailable trader level data from a known single-level trader. Label the next level's player-level threshold and standing (unchecked), not an overall claim that the next rank is met. No chart, color role, new settings path, or inspector redesign.
- **Data states:** Progress takes its no-mode, loading and no-catalog states from `ManualProgressController.progressCatalog` and the catalog status, never from `QuestTreeController.areaState`. It shows `progressUnavailableReason` inside Progress whatever the graph state; the tree's existing banner appears only for `QuestReady` (`lib/ui/quests/quests_screen.dart:368-375`).
- **Rejected:** Replace Tree on each switch, which loses canvas state. Put goals in the inspector, which hides them behind an unrelated quest selection. Apply inspector navigation to the hidden tree, which looks like a no-op to the player.
- **Reversal cost:** Low; the pane is presentation over read-only facts.
- **Important:** yes — the position and visible behavior of the new pane are user-facing.
- **Chosen by:** user (S3); after design review, the owner confirmed: “Both jump back to Tree (search, or that quest).”

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Goal counts | Finishes out of known-required, plus unchecked | Catalog totals only | Low | yes | user |
| S2 | Loyalty guidance | Recorded rank and next thresholds, standing unchecked, no spending | Guess rank or enter standing and spending | Medium | yes | user |
| S3 | View scope | Existing Quests patterns | New visual design ahead of M14 | Low | yes | user |
| S4 | Zero rank | Keep a real level 0 and account for it in quest gates | Drop the rank or trader | Medium | yes | user |
| D1 | Catalog and lower bound | Compatible optional fields; catalog minimum bounds unset gates | Separate download, version bump, fixed rank floor | Medium | yes | user |
| D2 | Projection | Pure queries with current recorded finishes and loyalty | Count availability or read the store again | Low | yes | user |
| D3 | Presentation and navigation | Existing Panel patterns; search and quest links return to Tree | Replace Tree, put goals in the inspector or route into a hidden Tree | Low | yes | user |

## Assumptions

- **A1:** The owner independently checked all 42 commerce values on the live regular and PvE feeds on 2026-12-01; only the committed 42-row snapshot was checked here. S2's no-spending decision does not depend on other modes or on the value staying zero; tests use frozen or synthetic input, not a live feed.

## Carried constraints

- **C1:** Unknown flags only count as unchecked and cannot contribute finishes even for a recorded finished task. Kind: invariant. Destination: spec: specs/quest-planning/spec.md → Requirement: Only recorded finishes count toward known quest goals.
- **C2:** Trader standing stays unchecked regardless of catalog threshold or separate scav-cooldown settings; no hand entry or spend row. Kind: deliberate gap. Destination: spec: specs/quest-tree/spec.md → Requirement: Loyalty lists requirements without verifying standing.
- **C3:** Preserve level zero as a valid catalog and recorded rank, distinct from unset; known quest locks cannot be bypassed by guessing one. Kind: invariant. Destination: ADR 0057.
- **C4:** Legacy caches without requirement rows remain usable; zero commerce and absent commerce must not merge. Kind: invariant. Destination: spec: specs/task-catalog/spec.md → Requirement: Stored trader levels retain requirements compatibly.
- **C5:** Unavailable local progress stays unknown while valid catalog counts remain available, including when a graph cannot be drawn. Kind: invariant. Destination: spec: specs/quest-tree/spec.md → Requirement: Quests has a read-only Progress view.

## Diagrams (FULL)

T1 — modules:

```mermaid
flowchart LR
  N[Existing catalog normalizer] --> C[Mode progress catalog]
  C --> R[Pure goal and loyalty queries]
  L[Manual progress projection] --> R
  R --> P[Quests Progress pane]
  C --> G[Existing Tree graph]
```

T2 — progress projection as read by the pane:

```mermaid
stateDiagram-v2
  [*] --> Unknown
  Unknown --> Current: first matching read succeeds
  Current --> Current: same-wipe revision read succeeds
  Current --> Unknown: mode or active wipe changes
  Current --> Unavailable: read fails
  Unknown --> Unavailable: read fails
  Unavailable --> Current: matching read succeeds
```

T3 — scope transition while a read is pending:

```mermaid
sequenceDiagram
  participant S as Progress controller
  participant P as Progress pane
  S->>P: Publish mode or wipe change
  Note over P: No old finished count or loyalty
  S->>S: Ignore superseded results or read the current wipe next
  S->>P: Notify on matching read
  Note over P: Pair current winners with the matching catalog only
```

T4 — snapshot compatibility:

```mermaid
flowchart LR
  W[Existing trader dataset] --> D[Decode numbers and optional requirements]
  D --> C[Catalog format 1]
  J[Older rank-only format 1] --> C
  C --> Q[Next-rank query]
  C --> G[Unset quest lower bound]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Mode catalog, rank list, optional requirements | Existing catalog refresh | Cached mode snapshot | Replaced by a successful refresh | Snapshot from the existing trader and task feeds |
| Active wipe's progress winners | Existing manual progress controller over the ledger | Current read projection | Effective mode, wipe, load/error or revision changes | Local ledger; Settings still writes via the existing setter |
| Tree state and view choice | Existing Tree controller for its session; Quests screen for its view choice | Mounted session | Existing Tree rules; start on Tree with a new screen | No persisted copy |
| Goal totals and visible loyalty | Pure query result | One render of Progress | Re-derived from matching catalog and current winners | No stored result |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Catalog parser | Optional malformed facts become unknown; invalid level number keeps that trader's levels unknown; a damaged stored block follows existing snapshot behavior | Next successful catalog refresh | Yes, existing refresh only | Progress names missing catalog or thresholds without inventing requirements |
| Progress read | No current scope or unreadable projection, so no player values appear as current | Existing controller's next successful read | Yes; Progress invokes no write | Player sees unknown finished counts and current loyalty, with the unavailable reason shown in Progress regardless of graph state |
| Graph build | Tree reports its existing graph error | Catalog refresh if warranted | Yes | Tree user; Progress remains usable |
| Pane or app closes | No new state is written or left partially applied | Reopen and derive again | Yes | No recovery message needed |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Optional trader requirement storage | At most one entry per existing validated trader level in the same snapshot | Missing values cost no new row; no second snapshot or request | Existing refresh and storage only | Adds linear work/bytes to the existing normalizer and cache, not another response or refresh |
| Visible goal calculation | One pass over active mode tasks, constant-size tally; only read a finished state when at least one goal requires it | No history scan, copying, cache or background job | None, synchronous | Still linear; do not generate widget rows for individual quests |
| Trader rows | One per trader with a known multiple-rank list, scrollable; select target by scanning that trader's ordered ranks | No nested horizontal scrolling | None, synchronous | Build trader rows lazily in the vertical scroll if needed by the chosen list primitive; no coupling to quest count |
| Outstanding operations | None owned by Progress | Existing coalesced progress reads and catalog refresh remain their owners | Existing only | No added queue, timer, worker or retry |

## Flow & State Gaps (FULL)

- When the catalog is not for the effective mode, display the existing choose-mode, loading, or no-data explanation instead of values. When the current projection is unreadable or has not arrived, keep catalog-derived counts but show finished and current loyalty as unknown. Compare `projectionCurrent` and the effective mode before reading winners; never hold a second copy of old winners across a scope change. During an ordinary same-wipe reread the existing projection remains readable until replaced or failed.
- When the catalog is present but the next rank's threshold is missing, label that threshold unknown. A known zero standing threshold is still unchecked; no Settings cooldown value is read. Do not infer the current rank from player level, standing or other quests. A known highest rank hides target lines; an unknown current rank shows Unknown; unavailable trader levels are not presented as highest.
- Returning from Progress keeps the existing tree canvas mounted. While hidden, Tree search and graph focus are excluded, including inspector focus return. Ctrl F and inspector quest-opening actions explicitly switch to Tree before carrying out the requested action; use the existing behavior for no graph or an open overlay. Where a mode changes while Progress is shown, Tree updates its existing mode session but does not move focus into the hidden view.
- The user compares the goal and loyalty numbers with their own game progress at M11 close. Agent proof uses the existing real-font offline harness and the frozen and synthetic fixtures only. The roadmap assigns reading real trader standing from a screenshot to M15.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Optional catalog requirement rows and old-cache decode | Yes | Already-persisted rank numbers must remain usable without a refresh | Versioned migration required by a wider snapshot redesign |
| Catalog floor for unset loyalty gates | Yes | Fence can be recorded at zero, making the old assumption wrong for any caller of the portable evaluator | Catalog no longer lists zero and a new game rule establishes a common floor |
| Mode/wipe check on the current projection | Yes, existing | A mode or wipe transition can publish before the next projection arrives | None while reads and mode changes are independent |
| Additional controller, goal cache, write path or threshold guesses | No | Nothing durable or async is owned by Progress; pure queries have fixed-size output for goal counts | Measured projection cost at larger catalogs, or a separately approved progress source |

## Risks / Trade-offs

- Old caches can still list a trader's ranks with unknown thresholds, or have no Fence ranks until a refresh supplies them; display the unknown rather than inventing a value.
- Treating missing rank lists conservatively keeps some level-one tasks locked and unchecked until the catalog or recorded loyalty supplies evidence. Valid one-based catalogs keep the old lower-bound behavior.
- A tree redraw caused by a real mode or catalog change still follows Tree's existing behavior; view switching alone does not reset its state.

## ADRs

- **In force, constraining this change:** ADR-0041 (typed local registers), ADR-0042 (portable and compatible catalog), ADR-0043 and ADR-0055 (task gates and unchecked reasons), ADR-0046 (local progress authority), ADR-0053 (catalog-derived planning, independent graph failure).
- **To record during apply:** ADR-0057 for the catalog-bounded loyalty floor and compatible optional requirements storage. Extends ADR-0042 and ADR-0055 without changing other gates. Update the architecture index in the same task.
