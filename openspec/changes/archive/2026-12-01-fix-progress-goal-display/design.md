# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The catalog feeds the suggestion rules (`packages/targrid_progress/lib/src/quest_graph.dart:138-156`), Progress (`lib/ui/quests/quest_progress_view.dart:31-62`) and the inspector (`lib/ui/quests/quest_inspector.dart:69-77`). Progress will also call the existing manual-progress controller. |
| T2 State | Yes | Access will persist in the active wipe alongside other manually entered values (`lib/domain/local_progress.dart:296-310,403-435`). |
| T3 Concurrency | Yes | A rendered edit can wait behind a write while its mode or wipe changes, and its committed value is read asynchronously (`lib/application/manual_progress_controller.dart:194-208,665-711,787-851`). |
| T4 Boundaries | Yes | The portable planning contract changes; access needs a new named v1 event field and a strict value/source rule (`packages/targrid_progress/lib/src/quest_graph.dart:200-205`, `lib/domain/local_progress.dart:357-375,403-435`). |
| T5 Volume | Yes | The catalog loop grows with the task list, and each actual edit or undo appends a record to retained history (`packages/targrid_progress/lib/src/progress_catalog.dart:259-269`, ADR-0041). |
| T6 Risk | Yes | An older strict decoder rejects an unrecognized event field (`lib/domain/local_progress.dart:367-375,477-483`), making the affected wipe unreadable (`lib/data/database_progress.dart:295-319`). The existing fence guards delayed writes (`openspec/specs/manual-progress/spec.md:172-188`). |

TIER: FULL

## Context

- See [proposal](proposal.md) for what changes. Goal math already counts only recorded `finished` winners for required quests; with no progress projection it still counts flags (`lib/ui/quests/quest_progress_view.dart:27-28,58-62`, `lib/application/quest_tree_controller.dart:381-387`, `packages/targrid_progress/lib/src/quest_catalog_queries.dart:81-124`). It does not depend on graph validity.
- The inspector and suggestion rules currently use the raw Lightkeeper flag (`lib/ui/quests/quest_inspector.dart:71-77`, `packages/targrid_progress/lib/src/quest_graph.dart:200-205`). Both Quests views and the tree graph use the correction-aware mode catalog (`lib/application/manual_progress_controller.dart:243-252`, `lib/application/quest_tree_controller.dart:503-517,541-554`). Catalog construction already walks immutable tasks and derives non-persisted fields (`packages/targrid_progress/lib/src/progress_catalog.dart:250-282,333-343`).
- Boolean and unset values already have named encoding and decoding. The register allowlist currently permits a Boolean only for objectives and requires the `self` ID for player targets (`lib/domain/local_progress.dart:283-310,344-375,403-435`). The database indexes and checks the named fields, not enum ordinals (`lib/data/database_progress.dart:301-310,352-379,794-799`).
- The manual controller supplies the mode epoch and active wipe fence, pending state, scoped write failures and guarded Undo/Redo (`lib/application/manual_progress_controller.dart:186-208,313-324,564-613,665-724`). It already keeps objective writes pending through the first read started after a successful write (`lib/application/manual_progress_controller.dart:168-172,682-692,726-731,847-851`). Quest controls already capture the displayed event for Undo/Redo (`lib/application/quest_tree_controller.dart:399-415`).

## Decisions

### D1: Derive one coverage bit on the effective catalog

- **Choice:** During the existing catalog construction pass, note whether any task is flagged Lightkeeper-required. Keep the bit out of JSON and use it in Progress, the inspector and suggestions. Keep `countQuestGoalFlags` and `countQuestGoalProgress` as literal flag tallies. The missing-coverage decision is separate from task availability, graph validity, and the player's finished quests or access entry.
- **Rejected:** Normalize all false flags to null, which would lose the upstream facts and change raw counts. Re-scan the catalog per inspector render or per suggestion, which repeats work and invites drift.
- **Reversal cost:** Low; there is no stored result.
- **Important:** No; the owner chose the visible rule in S2. This only chooses where it is derived.
- **Chosen by:** Agent.

### D2: Store access as its own manual player field

- **Choice:** Add a named `lightkeeperAccess` register tag for `target.field` on the player `self` target in the v1 ledger. Admit Boolean and unset only from manual sources. Check and uncheck are explicit true and false; no entry or Undo back to no prior entry is unset, which shows as an unchecked box with no claim about access. There is no separate Clear action. Reuse scoped append, first-entry wipe creation and compensation. Existing event bytes, SQLite schema and app version stay unchanged.
- **Rejected:** Put access in preferences, which would create another progress writer and need a separate undo history and wipe lifecycle. Reuse an objective, quest, loyalty or text value, which would conflate unrelated facts. Older strict v1 decoders reject the new register tag. Preserve their fail-closed behavior rather than skip rows.
- **Reversal cost:** Medium; once a player writes it, the register tag is durable.
- **Important:** Yes; this extends a durable contract and older builds cannot read wipes containing the new tag.
- **Chosen by:** User, 2026-12-01: "Approve, downgrades don't matter".

### D3: Use existing guards and feedback in Progress

- **Choice:** Capture the mode epoch and wipe at render for set and Undo/Redo, along with the exact displayed winner for compensation. Disable actions until the projection is current or while the register is pending. Extend the existing objective readback hold (`lib/application/manual_progress_controller.dart:687-691`) to the player `lightkeeperAccess` register, so the checkbox and Undo/Redo stay pending until the first read started after a successful append or compensation lands. Show scoped write failures in the goal. The checkbox remains available when the catalog is present but requirements are unavailable; keep the no-catalog view unchanged.
- **Rejected:** Keep widget-local access or optimistically toggle it. Either would be a second source of truth and could show a saved value after a write failure or mode change. Unfenced writes could follow the new wipe rather than the displayed one.
- **Reversal cost:** Low; no added state owner or async work.
- **Important:** No; existing manual-progress guarantees already define scope and failure behavior.
- **Chosen by:** Agent.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Kappa | Clarify the count and exclusions | Recount or present an overall fraction | Low | Yes | User |
| S2 | Missing Lightkeeper requirements | Unavailable and unknown | Assume false or guess quests | Low | Yes | User |
| S3 | Access | Manual, scoped and undoable | Infer access or finishes; add loyalty | Medium | Yes | User |
| D1 | Coverage source | Derived bit on effective catalog | Rewrite flags or repeatedly scan | Low | No | Agent |
| D2 | Access storage | Typed player register and existing ledger | Preferences or another field's register | Medium | Yes | User, 2026-12-01 |
| D3 | Write controls | Scoped fences and existing readback hold | Optimistic or unfenced widget state | Low | No | Agent |

## Assumptions

None.

## Carried constraints

- **C1:** Without any true Lightkeeper flag, do not claim a quest is outside that goal. Kind: invariant. Destination: spec: specs/quest-planning/spec.md → Requirement: Lightkeeper membership needs affirmative catalog data.
- **C2:** Access is separate from quest, trader and other player state and accepts only manual Boolean or unset. Kind: invariant. Destination: spec: specs/local-progress/spec.md → Requirement: Progress values are independent typed registers.
- **C3:** Access is not verified and does not add a loyalty row. Kind: deliberate gap. Destination: spec: specs/quest-tree/spec.md → Requirement: The player can record Lightkeeper access in Progress.
- **C4:** Readers keep failing closed on an unknown register tag. Access events are never skipped, dropped or rewritten for older-build compatibility. Kind: invariant. Destination: ADR 0059.

## Diagrams (FULL)

T1. Catalog coverage and local progress have separate inputs.

```mermaid
flowchart LR
  C[Effective mode catalog] --> G[Progress goal counts and coverage]
  C --> I[Inspector membership]
  C --> S[Suggestion membership]
  P[Current ledger winners] --> G
  P --> A[Access checkbox and Undo]
```

T2. Example transitions for a first check and a later uncheck. Undo restores the previous value for each edit, and Redo reapplies the value it removed.

```mermaid
stateDiagram-v2
  [*] --> Unset
  Unset --> Checked: check or Redo check
  Checked --> Unchecked: uncheck or Redo uncheck
  Unchecked --> Checked: check or Undo uncheck
  Checked --> Unset: Undo a check that replaced unset
```

T3. An edit waits on the existing progress queue.

```mermaid
sequenceDiagram
  participant UI as Displayed Progress control
  participant M as Manual progress
  participant Q as Progress queue
  UI->>M: Submit captured scope and action
  M->>Q: Enqueue only if scope still matches
  alt Scope still matches at execution
    Q-->>M: Commit manual event or return explicit failure
    M-->>UI: Publish current readback or scoped failure
  else Mode or wipe changed before execution
    Q-->>M: Drop without writing
  end
```

T4. One new field, same event envelope and database.

```mermaid
flowchart LR
  B[Owner-entered access] --> V[Validate manual player self Boolean or unset]
  V --> E[Named v1 event]
  E --> D[Scoped ledger and derived winners]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Lightkeeper coverage | Effective catalog construction | One immutable catalog | Recompute on catalog replacement, correction or decode | Current effective flags |
| Access value and history | Existing ledger writer via local progress queue | Durable within mode and wipe | A new wipe has its own register; rebuild derives winner from history | Local ledger |
| Current access projection, pending operation and failure | Existing manual progress controller | Attached view, current mode and wipe | Existing revision, read and fence rules | Committed winner for access; controller for action status |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Effective catalog or graph | With no current catalog, show existing no-data view; a failed graph does not hide the goals or access | Existing catalog refresh | Yes | Progress names missing catalog or Lightkeeper requirements; Tree keeps its graph error |
| Progress read | Withhold stale access and disable actions; show catalog requirements and the existing reason | Next successful current-wipe read | Yes | Progress displays loading or the read failure |
| Access append or compensation | Transaction preserves previous value on failure; a stale queued action does not write | Explicit new edit for a current scope, or existing reread for Undo conflict | No automatic retry | Progress shows the current-scope failure |
| Exit during write or readback | Commit is atomic; app state is not authoritative | Reopen and read current wipe | Do not replay a possibly committed edit | Next open shows the winning event |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Goal derivation | One bit per existing catalog; existing linear tally with constant-size result | No added task traversal at render for coverage | None | Linear in catalog size, no new per-task copies |
| Access actions | One pending operation/readback for the register and mode; existing shared queue and coalesced reader | Disable repeat action; persistence keeps existing ledger bounds | Existing store policy | One additional winner per wipe and one event per accepted action, no additional queue or reader |

## Flow & State Gaps (FULL)

- A first checked entry with no active wipe uses the existing fenced create-and-append path. While a new scope awaits a read, the checkbox shows no current value and accepts no action. A mode round trip invalidates an old callback by epoch even when its mode matches again.
- A stale Undo cannot compensate a replacement winner. On a committed write, the checkbox and Undo/Redo wait for the applicable read rather than applying a value in the widget. If it cannot be read, the existing projection error is shown instead.
- Unchecking records false, distinct from an absent entry. Neither changes quest counts, suggestions, trader levels, gates or states. An unsupported graph cannot suppress a valid catalog and current-wipe access. Current builds reopen histories from before the change without rewriting them.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Derived catalog coverage and raw flag retention | Yes | Avoid misleading all-false modes without erasing input data | A reliable explicit upstream coverage fact |
| Named register, existing scope fence, Undo/Redo and pending readback | Yes | Incorrect scope changes durable owner input; stale readback could expose the prior action | No alternative while modes and wipes can change asynchronously |
| New preference, store, migration, network request, background job, or guessed quest | No | Existing catalog and ledger own the data; no need to identify the missing requirements | A separately approved unlock dataset or a new format/rollback requirement |

## Risks / Trade-offs

- An older executable refuses the affected wipe after any access event is appended. It preserves those events rather than dropping the flag or mutating older progress. Reopen with this build or newer; Undo does not remove history and cannot restore old-reader compatibility.
- The existence of one true flag makes the listed Lightkeeper data usable; it does not prove a complete unlock chain. No new status claims more than the catalog records. The owner checks the live game; agent evidence is offline.
- Corrections participate in coverage. One affirmative correction makes the mode available and the other false flags read as not required. Correction authors must not supply an affirmative flag on an otherwise unsupported mode without its full set. This change adds no corrections or correction policy check.

## ADRs

- **In force, constraining this change:** ADR-0041 (strict typed ledger and compensation), ADR-0042 (immutable portable catalog), ADR-0044 (mode/wipe and shared queue), ADR-0046 (local progress authority), ADR-0053 and ADR-0055 (graph-independent goal data and suggestion semantics), ADR-0057 (correction-aware quest projection).
- **To record during apply:** ADR-0059 extends ADR-0041 with the manual-only access register and its downgrade behavior. It extends ADR-0053 and ADR-0055 so that Lightkeeper membership (not raw counts) is unchecked when the mode's effective catalog has no affirmative flag. Update the architecture index in the same task.

## Branch gate

Orca assigned the clean `bugfix/fix-progress-goal-display` worktree before planning, so Specwright’s clean-main switch-and-create step did not apply. The pinned `sw` 0.39.1 reported interface 3 and a clean Git branch. HEAD and local and freshly fetched `origin/main` were all `7532e2808f4ee0e186abb4a51790211779140cc5`. The OpenSpec root is in this worktree, and neither main ref contained this change in the archive. No branch or main checkout was changed by the gate.
