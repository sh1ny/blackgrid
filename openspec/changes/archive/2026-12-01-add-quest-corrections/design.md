# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Bundle reader, catalog publisher, quest progress projection and ledger undo share a new identity seam. |
| T2 State | Yes | The bundle outlives releases. It transitions a quest from provisional to official and then retires the hand-entered data without losing its key. |
| T3 Concurrency | Yes | Cached and refreshed snapshots race with each other and with queued manual edits. |
| T4 Boundaries | Yes | A bundled file becomes a maintenance contract; existing scoped undo accepts a confirmed identity pair. |
| T5 Volume | Yes | Existing event history can grow, including history under both quest keys. |
| T6 Risk | Yes | A wrong match could associate one quest's manual history with another quest. |

TIER: FULL

## Context

- Normalization builds keep/sell task requirements separately from the progress catalog, taking both from the same raw tasks (`lib/data/catalog_normalizer.dart:225-267`, `lib/data/catalog_normalizer.dart:448-478`). The snapshot encodes both sets of data (`lib/domain/catalog.dart:521-538`).
- The catalog publisher guards cached load by mode generation and refresh publication (`lib/application/catalog_controller.dart:64-89`); refresh commits the source candidate before guarding publication (`lib/application/catalog_controller.dart:130-149`). Settings already renders catalog problems beside Item data (`lib/ui/settings/settings_page.dart:432-446`).
- Manual progress reads the current catalog for its effective mode (`lib/application/manual_progress_controller.dart:232-241`) and the current scoped winners from shared access (`lib/application/manual_progress_controller.dart:774-792`). Quest Tree reads that same catalog (`lib/application/quest_tree_controller.dart:499-513`). Advice's separate `ProgressAuthority` reads from the shared access (`lib/application/progress_authority.dart:24-35`).
- All store work for the app proceeds through one queue (`lib/application/task_log_progress_controller.dart:333-352`); manual writes check the mode and wipe inside it (`lib/application/task_log_progress_controller.dart:354-363`, `lib/application/task_log_progress_controller.dart:459-479`). The ledger compares timestamp, source, device and event ID in that order (`lib/domain/local_progress.dart:485-496`).
- Undo checks one head, selects the predecessor by paged register history, and appends the linked compensation in the same transaction (`lib/data/database_progress.dart:826-863`, `lib/data/database_progress.dart:895-930`). Redo checks the current winner, verifies the undo link, and appends a normal later manual edit (`lib/application/task_log_progress_controller.dart:521-548`).
- Branch gate: the pinned `sw` (0.39.1, interface 3) reported the clean Orca-created `feat/add-quest-corrections` branch, not main. The dispatch requires reusing that worktree. The manual gate check verified HEAD and both main refs at `6810729d`, repo-local planning, and no existing active or archived change on either main ref. No branch or install files needed to change.

## Decisions

### D1: Match one scoped upstream identity and retire the payload, not the key

- **Choice:** Bundle versioned JSON with active and retired rows. A missing row resolves to a unique exact title and trader in its own mode, narrowed by a known faction when supplied. Explicit ID handles ambiguity. A known-ID patch never changes the quest ID. Retiring a missing row retains only its mode, provisional key and official ID.
- **Rejected:** Require an explicit upstream ID even for uniquely identifiable quests, or drop the entire row when the data catches up. The former delays the ordinary handoff; the latter loses the association on skipped releases.
- **Reversal cost:** high (owner-authored format and key stability).
- **Important:** yes — binding file and identity contract.
- **Chosen by:** user (item 221: “Title + trader, ask me only if ambiguous”; choice 1A).
- **Faction follow-up:** The owner confirmed on item 221 (event `e6111`) that an official quest marked Any or with no known faction remains a candidate for BEAR or USEC. Exclude the opposite faction and pin the ID if several candidates remain. An explicitly unrestricted observation excludes faction-specific candidates.

### D2: View two task-state registers as one history

- **Choice:** Compare original events across the pair for the quest projection. New edits are canonical; transactional Undo and queued Redo check both keys. The raw event payloads, raw winner indexes, incoming log IDs and storage formats do not change.
- **Rejected:** Append a synthetic copy of the provisional winner. It discards the predecessors Undo needs, can change tie-breaks and creates false history.
- **Reversal cost:** high (manual history would otherwise be changed or need repair).
- **Important:** yes — durable progress and conflict order.
- **Chosen by:** user (item 221: “Carry full history, undo works”; choice 2A).

### D3: Publish the effective quest view next to the upstream snapshot

- **Choice:** Derive the view on both loads; keep the source snapshot and its stored form unchanged. Route the effective view only to the quest readers below; show correction diagnostics in Settings. No separate freshness clock.
- **Rejected:** Apply corrections to raw wire data before normalization. That changes item requirements, can reject a source refresh on local data, and cannot fix an older cached input without a fetch.
- **Reversal cost:** medium.
- **Important:** yes — binds consumers, visible diagnostics and advice scope.
- **Chosen by:** user (item 221: “Quests only for now”; follow-up for spoken reminders: “tarkov.dev only, like keep/sell”).

| Reader | Catalog | Progress |
|---|---|---|
| Manual progress, Quest Tree, quest suggestions and goals | Effective quest view | Join task-state winners; keep all other registers unchanged |
| Quest checklist and its map marker filter | Effective quest view | Same quest projection as manual progress |
| Spoken quest-item, failed-task and air-filter reminders | Raw upstream snapshot | Existing raw progress; failed-task check still reads restartability from the raw catalog |
| Keep/sell (`DecisionEngine`), item requirements and raid timers | Raw upstream snapshot | Existing raw progress |

### D4: Keep retired keys and cap the file before release

- **Choice:** Retain issued mappings indefinitely. Validate separate active and retired caps, a file-byte cap, and portable key lengths in the offline build checks (see Resource Bounds).
- **Rejected:** Expire retired rows. A skipped update would then hide existing progress, with no source to recover the association.
- **Reversal cost:** high (a deleted binding can strand user progress).
- **Important:** yes — binds the stored catalog maintenance format.
- **Chosen by:** user (item 221: “Keep forever (size-capped file)”).

### D5: Conflict on a stale Undo or Redo binding

- **Choice:** If the pair shown at submission does not equal the pair accepted at queue entry, report a conflict without recording an event.
- **Rejected:** Drop the action silently or apply it to a pair the player did not see.
- **Reversal cost:** medium.
- **Important:** yes — visible failure and protection against writing the wrong quest.
- **Chosen by:** user (item 221: “Show a conflict, change nothing”).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Authoring | Owner observations after merge; synthetic fixtures | Pre-populated or collected data | medium | yes | user |
| S2 | Surface | Quests only | Keep/sell item list | medium | yes | user |
| S3 | History | Preserve all task-state history and Undo/Redo | Copy just the winner | high | yes | user |
| D1 | Match and retirement | Scoped unique title/trader; retired identity | IDs only or deletion | high | yes | user |
| D2 | Handoff | Join state history without rewriting | Synthetic replacement event | high | yes | user |
| D3 | Publication | Separate quest projection; advice, timers and spoken reminders stay raw | Change upstream readers | medium | yes | user |
| D4 | Retention | Keep every mapping; check separate caps before release | Expire old mappings | high | yes | user |
| D5 | Stale undo or redo | Report conflict and do not write | Silent drop or new pair | medium | yes | user |

## Assumptions

None.

## Carried constraints

- **C1:** The owner keys and review evidence are mode specific. The app does not fetch or collect correction facts; synthetic examples never enter the production asset. Kind: invariant. Destination: spec: specs/task-catalog/spec.md → Requirement: Quest corrections come from recorded task screen observations.
- **C2:** Do not give the bundled quest view authority over item requirements or persist it as upstream data. Kind: rejected alternative. Destination: spec: specs/task-catalog/spec.md → Requirement: Quest corrections change the quest view without changing its source snapshot.
- **C3:** Retire the payload, not a confirmed missing-quest key. Never reuse that key for another quest. Keep retired mappings without an expiry and enforce separate file caps during maintenance. Kind: invariant. Destination: ADR 0057.
- **C4:** Join exactly the state fields for the confirmed pair; do not infer objective identity or write synthetic transfer events. Kind: deliberate gap. Destination: spec: specs/manual-progress/spec.md → Requirement: Quest state follows a confirmed official ID.
- **C5:** Advice, raid timers and spoken reminders keep raw per-ID progress and upstream data, not the join used in quest views. Kind: deliberate gap. Destination: spec: specs/task-catalog/spec.md → Requirement: Quest corrections change the quest view without changing its source snapshot.
- **C6:** Reserve `local-quest:` and keep every provisional quest and objective key within the ledger's canonical identity byte budget. Kind: invariant. Destination: spec: specs/task-catalog/spec.md → Requirement: Correction keys fit the progress ledger.
- **C7:** Conflicts caused by a changed pairing never write a compensation or redo against either old or new pairing. Kind: invariant. Destination: spec: specs/manual-progress/spec.md → Requirement: Undo and Redo follow both quest identities.

## Diagrams (FULL)

### T1: Component graph

```mermaid
flowchart LR
    A[Owner JSON asset] --> B[Correction reader and matcher]
    C[Upstream snapshot] --> B
    B --> D[Quest view and diagnostics]
    D --> E[Manual progress, tree, suggestions, goals, checklist, marker filter]
    D --> F[Queued quest writes]
    F --> G[Scoped event ledger]
    G --> E
    C --> H[Keep/sell, timers, spoken reminders]
    G -->|Raw winners| H
```

### T2: Entry lifecycle

```mermaid
stateDiagram-v2
    [*] --> Active
    Active --> Provisional: source absent for missing entry
    Active --> Patched: known source facts differ
    Active --> NeedsReview: ambiguous or unusable entry
    Active --> CaughtUp: one missing match or patch facts equal
    CaughtUp --> RetiredIdentity: owner drops missing payload and records official ID
    CaughtUp --> [*]: owner drops a known-ID patch
```

### T3: Publication and queued edits

```mermaid
sequenceDiagram
    participant C as Catalog controller
    participant P as Shared progress queue
    participant L as Scoped ledger
    Note over P: Provisional edit waits behind other work
    C->>C: Resolve aliases and publish accepted mode view
    C-->>P: Latest accepted aliases for this mode are readable
    P->>P: At operation entry, check scope fence and read alias
    P->>L: Append to official task state
```

### T4: Identity and history flow

```mermaid
flowchart LR
    A[Provisional task events] --> C[Compare original events]
    B[Official task events] --> C
    C --> D[Quest state and action]
    D --> E[Guarded undo transaction]
    A --> E
    B --> E
    E --> F[Official compensation linked to original event]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Active observations and retired keys | Repository owner | Bundled release | Edit the file; never reuse an issued key | `assets/quests/corrections.json` |
| Parsed corrections or unavailable result | Bundled asset adapter | App instance | Read lazily once; a new app version reads its own asset | The shipped asset |
| Upstream snapshot | Existing catalog load/refresh path | Persisted per mode | Existing publishes, commits and freshness | Unmodified source snapshot |
| Effective catalog and diagnostics | `CatalogController` | Current accepted publication | Replace/reset alongside the existing snapshot selection and publication fences | Derived from the current source snapshot and asset |
| Latest accepted aliases per known mode | `CatalogController` | App instance | Replace on an accepted view for that mode; never from an ignored result. Temporarily clearing the visible view during a switch does not clear a queued write's last accepted identity. | Read-only derived map, not cached history |
| Quest winning events | `ManualProgressController` | Attached projection | Apply the current aliases to the latest successful scoped winners; reproject when the view changes | Existing ledger event bodies |
| Raw events, raw heads and revisions | `BlackgridDatabase` | Durable scoped history | Existing writes and rebuilds, with the same raw registers and event order | Existing event ledger |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Bundle adapter/decoder | Missing, oversize or structurally corrupt file leaves source data usable | Fix bundled file in a release | Yes; no writes exist | Settings diagnostics |
| Matcher | Invalid references or conflicting claims skip affected rows rather than hide upstream quests | Owner corrects row or pins the intended ID | Yes; no state is rewritten | Settings diagnostics with keys and candidate IDs |
| Catalog publisher | Failed store save or superseded mode cannot publish candidate aliases or quest rows | Normal cache or later refresh; file not rewritten | Yes | Existing catalog error or next valid publication |
| Progress queue | Scope changed before work starts, or accepted pair changed before Undo or Redo | Existing fence drops an out-of-scope edit; stale pair returns conflict and refreshes the projection | Yes against the current scope and view | Quest control |
| Ledger | Invalid pair, newer winning event, storage failure or interruption prevents the undo commit | Existing error and readback; exact undo request replay is unchanged | Yes under existing request ID rule | Quest control; the original history remains available |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Bundled JSON and parser | 1 MiB UTF-8 before decode; at most 256 active rows and independently 4,096 retired rows | Runtime rejects oversize assets with a diagnostic; the offline repository test rejects an asset over any cap, and prints a maintenance warning at 80% of any cap so capacity can be raised before shipping | One local asset load; no network or new timeout | 30 and 300 retired rows fit; 300 active rows require review. Retired mappings are never trimmed to meet caps. |
| Matcher and diagnostics | Scan each validated task catalog once to index the active title/trader keys; at most one affected-row diagnostic per row, with at most eight candidate IDs and a count for the rest | Refuse ambiguous claims; no guess based on list order | Synchronous pure merge after asset load; empty input returns the upstream model | Linear in catalog and file size; no scan per correction |
| Projection and aliases | Existing winners map plus copy only if a matched provisional state actually exists; one alias index per known mode | Allocates no alias/projection copy for an empty asset | Uses existing reads and queue | Additional keys bounded by the asset, not history length |
| Undo lookup | Two indexed head lookups and at most two paged predecessor traversals using the existing page limit | Continue paging; only one page per traversal in memory | Existing store admission, no retry loop added | Time grows only with the two relevant histories, not unrelated registers |

## Flow & State Gaps (FULL)

### File and matching

- `formatVersion: 1` root has `corrections` and `retired` arrays. A row declares `mode` (`pvp`, `pve`, `seasonal`; `lib/domain/catalog.dart:5-9`), `key` (`local-quest:<slug>`), and, for an active row, `gameVersion` and a calendar-valid `observedOn` (`YYYY-MM-DD`). Active `kind` is `missing` or `patch`. `missing` names English `title` and `traderId`, optionally known `faction` and `catalogId`; `patch` requires `catalogId`. `retired` rows hold only `mode`, `key` and `catalogId`. Reserve the prefix for authored keys. Both quest and objective slugs contain 1–96 lowercase ASCII letters, digits or hyphens, starting and ending with a letter or digit. The longest combined `quest-key/objective-slug` uses 207 canonical JSON bytes including quotes, below the ledger limit (`lib/domain/local_progress.dart:12`, `lib/domain/local_progress.dart:264-265`). Treat longer or invalid keys as structural errors.
- Observed `facts` can override name, trader, map, minimum level, faction, restartable and goal flags and ordered item rewards. Missing rows use their title and trader as identity facts, not separate overrides. Omission never supplies a false flag or a known empty list. Missing prerequisites and unlocks stay unknown; on a patch keep upstream prerequisite, gate and fail-condition data not supplied by the file. Do not copy a full upstream row into the correction. Reference IDs are identities looked up in the existing catalog, not new sources for observed facts.
- For objective observations, an official objective ID can patch its existing description, count, optional flag or maps in place, retaining its type, ID and facts. A new authored objective declares a stable row-local key and description, with optional count, optional flag and maps; use `quest-key/objective-key` as its ID and leave unknown type-specific facts unknown. If a distinct official objective uniquely matches those supplied facts within the same quest, keep it instead. An ambiguous objective match skips that patch with a diagnostic. No aliased objective progress. Test the file and publish a synthetic sample outside the asset bundle. Verify zero production rows for this change as release evidence, not as a standing test that prevents the owner's later entries.
- Compare names only after trimming, collapsing whitespace and lowercasing; do not fuzzy-match, strip punctuation or use list order. Match against the upstream display title, not a generated slug; if the dictionary is missing for the entry's mode, do not claim a title-based match. Report it and do not introduce a potentially duplicate provisional row until a translated catalog or explicit ID is available. If an explicitly pinned missing target is absent in an otherwise usable catalog, report it and keep the active provisional row, with no alias. A retired row never supplies a quest when its canonical ID is absent.
- Validate input shape, namespaces, distinct per-mode keys and observation fields before applying. Once the source is known, check relevant trader/task/explicit objective references. Resolve claims across all rows before publishing: two provisional keys cannot map to one official state register, and two patches cannot own the same official fact set. A retired alias and a separate active patch can coexist because only one claims the identity. Produce diagnostics and leave conflicting source rows untouched. Publish a patched row only if observed fields differ; otherwise use the source row and report caught up.

### Publication and queuing

- A pure view builder consumes one already-validated snapshot. `CatalogController` uses one asset future, derives the view in cached and fresh paths, then assigns it with the source snapshot behind the same fences. In the refresh path, resolve the local result after fetch and before entering the save failure stage; only a source commit failure is reported as a save error. Expected asset, reference and matching failures become diagnostics, never exceptions from the view builder. The raw snapshot—not the overlay—is committed. An absent task block with applicable corrections leaves the quest view unavailable and reports why. Empty correction input returns the upstream model. The initial local load can extend only by the local asset read, not by network or database work.
- If cache already resolves a quest, an older or incomplete source does not prove a different binding. The file's explicit match is authoritative where present; an auto match is derived from the accepted source, not a new permanent record. If later source loses or ambiguates that match before the owner confirms the retirement, do not guess another relationship from progress. The two event histories remain intact and reconcile again on the next uniquely matching or explicitly pinned source. A retired mapping restores the association on any release jump once the official task is present.
- Manual progress uses the effective view and only joins task-state winners; keep the immutable raw events as values (their real target IDs may differ from the displayed key). Use the current accepted aliases when publishing a read, not a captured alias from before a refresh. Reproject a retained same-mode read on publication so displayed states and available actions use one view. Stale mode progress still uses the existing generation fence.
- A queued edit resolves the accepted alias as it enters the serial operation, after checking the existing fence. An edit already in the store before publication can still finish at the provisional ID; its event participates in the joined register on read. Capture the effective pair (including none) with the shown Undo or Redo action, or at dispatch for an un-fenced action. Undo and Redo resolve the pair again at queue entry after the scope fence. If it differs, return `ProgressUndoConflict` without a write. Pass only the current pair to ledger Undo, which checks both raw heads and finds the greatest strict predecessor from either register inside its existing transaction. Undo writes the canonical target and preserves `undoOf`. Redo compares canonicalized task-state targets, chooses the joined winner, and appends a canonical event under its existing time floor. Ordinary non-aliased manual actions are unchanged.
- Do not splice or rewrite old events, create a wipe because of a correction, or add an idle job to visit existing wipes. Each accepted view covers its mode; the progress view still reads only its active scope. Restart with the same source and asset produces the same association, including for a wipe never opened during the handoff release.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Bundled retired identity table | Yes | Release skips would otherwise strand progress under an unlisted ID | A different durable, portable identity source that covers skipped releases |
| Transactional pair-aware Undo | Yes | A newer official event can win while an older provisional one is being undone | No requirement to preserve full history or guarded undo |
| Mode and freshness fences shared with catalog | Yes | Late data from old mode can otherwise affect quest writes in the current mode | A single synchronous catalog source |
| Sticky inferred identity in a new DB table | No | The owner can confirm a match in the existing file; auto matches remain derived and safe to reconsider | Evidence of upstream flapping that cannot be handled by pinning and retirement |
| Fuzzy matching or inferred prerequisite/identity data | No | A plausible wrong identity can attach a user's progress to another quest | None in this change's data policy |
| Separate refresh/cache, sync, history rewrite, objective identity migration | No | Nothing requires an additional network/persistent service or authorizes guessing objective identity | A separately approved change and evidence of a concrete need |

## Risks / Trade-offs

- A unique same-title same-trader match can still be wrong if the game reuses both; constrain by a known faction, provide exact-ID pinning and report the matched ID. Keep original history reversible instead of rewriting it.
- Two equal-time events must keep their original tie-breakers. Reuse the comparator rather than reconstructing events. Cover deterministic ties, unset, stale undo, and release jumps with synthetic fixtures.
- Unknown task-screen facts may make a provisional quest's availability unchecked. That is preferable to a fabricated unlock path.
- A quest finished only at a provisional key can look finished in Quests while keep/sell still counts the official quest's items as needed. This errs toward Keep. The quest-item reminder likewise does not use a provisional started state.

## ADRs

- **In force:** ADR-0041 (immutable scoped ledger and deterministic winner order), ADR-0042 (portable source catalog and optional snapshot block), ADR-0043 (pure availability rules), ADR-0044 (one queue and active wipe per mode), ADR-0046 (raw progress authority for advice), ADR-0053 (quest planning is derived from a mode catalog), ADR-0055 (recorded task state takes precedence).
- **To record during apply:** ADR-0057, extending ADR-0042, ADR-0044 and ADR-0053, carrying ADR-0055's record precedence to joined task state, and superseding only ADR-0041's upstream-only catalog identity and single-register-only undo clauses where a confirmed task-state pair applies. Update the architecture index and the quest/progress seams, not the roadmap.

## Open Questions

None.
