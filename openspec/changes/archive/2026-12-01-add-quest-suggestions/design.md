# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | No | The existing portable package projects more facts; no new runtime module or process. |
| T2 State | No | No new progress registers, caches, or transitions. The result is a projection. |
| T3 Concurrency | No | Both queries remain synchronous. |
| T4 Boundaries | Yes | Public, shared planning query and a changed package availability contract. |
| T5 Volume | No | Work is over finite catalog and progress snapshots; no history, queue or growing cache. |
| T6 Risk | No | No writes, deletion, credentials or network changes. |

TIER: FULL

## Context

- The parser retains minimum level, prerequisites and trader gates (`packages/targrid_progress/lib/src/parse_progress_catalog.dart:159-184`), distinguishes empty lists from missing ones (`packages/targrid_progress/lib/src/parse_progress_catalog.dart:331-332`), and retains numeric zero (`packages/targrid_progress/lib/src/parse_progress_catalog.dart:366-372`). It keeps dialogue IDs and traders (`packages/targrid_progress/lib/src/parse_progress_catalog.dart:278-303`) and derives directed alternatives from task-status fail conditions (`packages/targrid_progress/lib/src/parse_progress_catalog.dart:112-148`).
- Recorded quest state takes precedence (`packages/targrid_progress/lib/src/task_rules.dart:30-51`). Level zero already passes (`packages/targrid_progress/lib/src/task_rules.dart:54-64`). Unset nontrivial loyalty (`packages/targrid_progress/lib/src/task_rules.dart:76-99`) and dialogue (`packages/targrid_progress/lib/src/task_rules.dart:184-200`) are unchecked and do not lock (`packages/targrid_progress/lib/src/task_rules.dart:214-221`). Only exact alternative status matches block today (`packages/targrid_progress/lib/src/task_rules.dart:136-150`).
- The current ledger has a quest state and a trader loyalty register, but no dialogue register (`lib/domain/local_progress.dart:23-33,408-415`). The quest-state writer creates a `ProgressTaskState` or an explicit unset through the existing append path (`lib/application/manual_progress_controller.dart:506-534`).
- The planning graph stores one catalog's task index (`packages/targrid_progress/lib/src/quest_graph.dart:64-74`) and direct prerequisite edges with their statuses (`packages/targrid_progress/lib/src/quest_graph.dart:34-46`, `packages/targrid_progress/lib/src/quest_graph.dart:121-138`). A bad prerequisite graph fails its construction alone (`packages/targrid_progress/lib/src/quest_graph.dart:35-39`, `packages/targrid_progress/lib/src/quest_graph.dart:60-62`).
- The frozen regular excerpt shows reciprocal completion conflicts with active prerequisites in the Chemical Part 4 group (`packages/targrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:6-8`) and the Between Two Fires group (`packages/targrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:16,20,35`). Each group's siblings are reciprocal without an active prerequisite between them: Out of Curiosity and Big Customer (`packages/targrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:7-8`), and Decisions, Decisions and Surprise Gift (`packages/targrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:20,35`). D4 infers acceptance locks only for those sibling pairs, not for the pairs with an active prerequisite.
- Branch gate: pinned `sw` 0.39.1 reported interface 3. The Orca checkout was already on the authorized clean `feat/add-quest-suggestions` branch at `aabe36d0`; it cannot pass a new-branch gate that requires main. Manual checks resolved the planning root to this same worktree, fetched `origin/main`, confirmed the branch base is its ancestor, and checked that neither main ref contains an archive of this name. No checkout or branch was created by this change.

**Fixture evidence:** Use synthetic wire rows for level-zero cases and acceptance-exclusive groups; use the existing frozen regular and PvE excerpts for observed gates. In the regular excerpt, starting Chemical Part 4 leaves Out of Curiosity and Big Customer available. Starting Out of Curiosity locks Big Customer with `AlternativeAccepted` and leaves Chemical Part 4 available if its prerequisite is met. Finishing Big Customer locks both peers with `AlternativeTaken`. Prove the same three cases for Between Two Fires, Decisions, Decisions and Surprise Gift. Do not edit frozen source facts or recapture the feed.

## Decisions

### D1: Attach suggestions to the mode's planning graph

- **Choice:** `QuestGraph.suggest(mode, progress, {table})` reuses the already built graph. The graph retains the source `ProgressCatalog` instead of retaining only its task-ID index. The caller still supplies the mode, as for `evaluateTasks`. The immutable suggestion holds the task, availability, direct edges, and independent tri-state goal reasons. Include nonterminal locked and started tasks; use catalog order and no ranking.
- **Rejected:** Pair an arbitrary graph with a separately supplied catalog, re-index prerequisite edges, or build a ranking. A separately supplied catalog can drift from the graph after a refresh, a second index duplicates data, and there is no approved weighting rule.
- **Reversal cost:** medium.
- **Important:** yes — public planning contract.
- **Chosen by:** agent.

### D2: Separate readiness from eligibility to show a suggestion

- **Choice:** Finish-now is blocked by a checked failure, unchecked by any unresolved availability reason in an otherwise unblocked result, and finishable when availability is known. Carry both reason lists even with a known blocker. Goal membership and outgoing link metadata are independent of readiness. This is gate readiness, not proof of objectives, inventory or a turn-in.
- **Rejected:** Use `available` as a boolean for finish-now; M9 can return available with unknown gates. Also reject adding an objective/inventory tracker to this projection.
- **Reversal cost:** medium.
- **Important:** yes — controls what a later list can call ready.
- **Chosen by:** agent.

### D3: Make known but unconfirmed loyalty and dialogue explicit locks

- **Choice:** Only a known nontrivial loyalty requirement with no recorded value and a known dialogue row lock from the unchecked list. Add `comparison` and `required` to `LoyaltyUnset`. Preserve the existing comparison/trivial floor and checked low loyalty. For dialogue, use state-first precedence: a started or terminal quest record (including manual) supersedes its entry gates, while clearing it or recording a restartable failure restores the dialogue lock. Retain the trader IDs; never infer a conversation or create a parallel progress register.
- **Rejected:** Pass unresolved gates or mark them false. Also reject a dialogue flag stored by a new manual writer; M11 adds no writer or UI, and the existing quest-state register covers known acceptance.
- **Reversal cost:** medium.
- **Important:** yes — changes the shared M9 status contract and its relationship to progress.
- **Chosen by:** agent.

### D4: Use reciprocal completion conflicts for pick-one choices

- **Choice:** For a not-started quest, match an explicitly listed alternative status first (`AlternativeTaken(taskId)`). Also lock on a started alternative when the two quests list each other as completion conflicts, unless either accepts the other as an active prerequisite. An unknown prerequisite status between the pair leaves the inference unchecked. Check only direct pairs; simultaneous recorded starts retain M9 precedence. Use `AlternativeAccepted(taskId)` for the inferred lock, and `AlternativeStatusUnknown(taskId)` when the prerequisite or alternative statuses prevent checking a recorded peer. Both name the relevant peer.
- **Rejected:** Apply every complete-only row on acceptance; many rows can be one-way or explicitly permit both quests to be active. Also reject guessing groups by same trader, loyalty level, dialogue, name, or transitive reach, or waiting for turn-in in a known pick-one pair.
- **Reversal cost:** medium.
- **Important:** yes — alters when a quest is shown locked, based on a catalog relation.
- **Chosen by:** agent.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Milestone boundary | Rules only | M14 view in M11 | Medium | Yes | User |
| S2 | Season 1 scope | Honor explicit gates | Default claim or feed-shape rejection | Medium | Yes | User |
| D1 | Query ownership | One graph and its catalog | Independent graph/catalog inputs or ranking | Medium | Yes | Agent |
| D2 | Readiness | Known gates only, typed reasons | Boolean from `available` or more tracking | Medium | Yes | Agent |
| D3 | Unconfirmed gates | Unchecked locks; existing recorded-state precedence | Pass uncertainty or add a new progress register | Medium | Yes | Agent |
| D4 | Choice evidence | Explicit statuses (`AlternativeTaken`); direct reciprocity without an active or unknown prerequisite (`AlternativeAccepted`) | Broader inference or wait for turn-in | Medium | Yes | Agent |

## Assumptions

- **A1:** The [upstream patch notes](https://steamcommunity.com/games/3932890/announcements/detail/686386819418294181) describe trader-level distribution and removal of the sales-volume requirement, not the encoding of pick-one groups. This is external, not checked against branch code. Depends on it: none.
- **A2:** The authoritative main roadmap at `7ce952bb` has separate suggestion and Season 1 availability criteria and moves the list to M14, as stated in the owner dispatch. This worktree's base predates that commit, so check the main ref rather than this checkout's file. Depends on it: S1 and the proposal's Why.

## Carried constraints

- **C1:** Availability and suggestions share the catalog but not persistence, UI or a new log source. Kind: invariant. Destination: ADR 0055.
- **C2:** Readiness does not certify objectives or inventory. Kind: deliberate gap. Destination: spec: specs/quest-planning/spec.md → Requirement: Finish-now suggestions do not infer missing progress.
- **C3:** Empty prerequisites and level zero are not missing fields or catalog health signals. Kind: invariant. Destination: spec: specs/task-availability/spec.md → Requirement: Season 1 quest gates do not depend on level or prerequisite presence.
- **C4:** Only direct reciprocal completion conflicts without an active or unknown prerequisite between the pair extend the listed statuses to acceptance. Use `AlternativeAccepted`, distinct from an exact status match, and do not infer a group from shared metadata. Kind: invariant. Destination: ADR 0055.
- **C5:** Unchecked loyalty and dialogue may lock; accepted quests come from the existing progress snapshot, not inferred dialogue. Kind: invariant. Destination: ADR 0055.
- **C6:** Availability can be locked with only unchecked reasons. A nonempty checked list on a locked result means at least one confirmed blocker or an acceptance lock under ADR 0055 (`AlternativeAccepted`). Update the evaluator and both available and locked enum comments to match. Kind: invariant. Destination: doc comment: packages/targrid_progress/lib/src/task_availability.dart AvailabilityStatus.

## Diagrams (FULL)

```mermaid
flowchart LR
  C[Mode task catalog] --> G[QuestGraph: direct edges]
  C --> A[M9 availability rules]
  P[Local progress snapshot] --> A
  G --> S[Suggestions]
  C -->|Goal flags| S
  A -->|Status and reasons| S
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Catalog and graph | Their constructors | One mode snapshot | Replace with refreshed catalog and graph | Parsed catalog; graph is derived |
| Task and loyalty facts | Existing winning progress events | One mode and cycle | Caller supplies a new snapshot when winners change | Existing event store |
| Choice index and suggestion results | Evaluation call | Temporary index; immutable returned result | Recompute from inputs | No durable copy |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Graph construction | Existing malformed-graph exception; no partial graph | Retry with a valid catalog | Yes | Planning caller, without discarding the catalog |
| Availability and suggestions | A missing fact yields its typed unchecked reason, not a readiness claim | Supply refreshed catalog or new current progress | Yes | Caller sees status and distinct reasons |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Pick-one lookup | One map of completion conflicts of recorded started tasks only | Ignore task IDs outside the catalog; no persistence | None | Linear in recorded states and relevant alternative edges |
| Results | At most one availability and one suggestion per task; reuse existing direct-edge lists | Stop at the supplied catalog size | None | Linear in tasks and gates; no per-suggestion graph walks |

## Flow & State Gaps (FULL)

The caller supplies one mode's immutable catalog and current progress; the calculation observes no incremental writes. Evaluation never retains the progress or result for the next run. An unset winning record is absent in the supplied snapshot. Recorded accepted and terminal state is stronger than an entry gate, including when a refresh later revises its requirements. Known and unchecked reasons can coexist; neither hides the other.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Index direct completion conflicts for recorded started quests | Yes | Tests reciprocity without repeatedly scanning each sibling's links. Remove inferred pairs with an active prerequisite and mark pairs with an unknown prerequisite before evaluating statuses. | Explicit catalog group metadata |
| Feed-shape guard, synthetic batch rules or dialogue inference | No | Gate rows already tell which facts are known; typical low-level tasks are not bad data | A source-owned field that represents the exact missing condition |
| New dialogue store or app adapter | No | Quest acceptance is already recorded; no UI consumes these rules here | A separate approved manual conversation feature |

## Risks / Trade-offs

- Big Customer and Surprise Gift can look locked after taking their siblings, even if the game still allows accepting them: the feed records only turn-in conflicts for those sibling pairs. The reason distinguishes that inference. Explicit active prerequisites rule it out for the affected pair, and a recorded start on either quest still wins. One-way turn-in conflicts do not close on acceptance.
- With no current loyalty or acceptance record, more quests remain locked. Their unchecked reasons name the missing fact instead of claiming known failure.
- An opening quest with dialogue, such as First in Line (`packages/targrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:2`), stays unchecked and locked until the player accepts it and current progress records that fact.

## ADRs

- **In force, constraining this change:** 0042, 0043, 0046, 0053.
- **To record during apply:** 0055 partially supersedes 0043's unchecked-gates-never-lock rule and extends 0053 with a new graph-hosted query over those same rules. The two existing dependency lookups still do not evaluate availability.
