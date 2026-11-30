# Quest graph design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Adds a quest planning module alongside the package's catalog and availability modules, exported separately today (`packages/blackgrid_progress/lib/blackgrid_progress.dart:4-10`). |
| T2 State | Yes | Item grant facts join the existing optional persisted task catalog (`lib/domain/catalog.dart:535-554`). There is no separate store or planning cache. |
| T3 Concurrency | No | Refresh already normalizes a completed wire candidate off the UI isolate (`lib/data/catalog_client.dart:109-130`). The new rules are synchronous and add no jobs or messages. |
| T4 Boundaries | Yes | Adds a shared Dart interface and optional fields to stored format 1 (`packages/blackgrid_progress/lib/src/progress_catalog.dart:233-254,275-281`). |
| T5 Volume | Yes | Work depends on catalog task and prerequisite counts; the existing input is a keyed collection (`packages/blackgrid_progress/lib/src/parse_progress_catalog.dart:20-22,293-303`). |
| T6 Risk | No | Rules only read public catalog facts. No progress writes, money movement or user data. |

TIER: FULL

## Context

See [proposal](proposal.md) for scope. The normalizer already passes the existing tasks dataset to the package parser (`lib/data/catalog_normalizer.dart:470-478`). The parser retains Kappa and Lightkeeper as nullable booleans and maps `taskRequirements` separately from alternatives and objectives (`packages/blackgrid_progress/lib/src/parse_progress_catalog.dart:167-187,341-344`). Task references are validated against the mode's task IDs on wire parse (`packages/blackgrid_progress/lib/src/parse_progress_catalog.dart:20-23,175-182,327-335`). The catalog factory keeps source order and builds a task ID index; it does not validate graph structure (`packages/blackgrid_progress/lib/src/progress_catalog.dart:189-221`). Prerequisite records have both typed and raw status lists (`packages/blackgrid_progress/lib/src/progress_catalog_tasks.dart:205-237`). The earlier availability fixture intentionally selects a small reference-closed excerpt (`packages/blackgrid_progress/test/fixtures/tarkov_dev/SOURCE.md:3-9`), and its test enforces that scope (`packages/blackgrid_progress/test/task_rules_fixture_test.dart:232-242`).

## Decisions

### D1: One mode graph, trader views, and direct unlocks

- **Choice:** Build one `QuestGraph` from a `ProgressCatalog`. Its trader view lists local tasks, unique external prerequisites and the incoming edges into local tasks. A cross-trader edge belongs to the dependent's trader view; the reverse lookup keeps it across trader boundaries. Use the original prerequisite record for the edge's statuses. A path lists all reachable prerequisite IDs in deterministic prerequisite-first order and identifies nodes with unknown lists, including the target if needed. Direct unlocks report only immediate dependents and their prerequisite records. These queries do not evaluate player eligibility.
- **Rejected:** Isolated trader graphs with cross-trader edges only in a mode-wide result and transitive unlock counts. The trader view would lose facts its callers need and the direct effect of a quest would be unclear.
- **Reversal cost:** Medium. The tree and suggestions would need new query semantics.
- **Important:** yes (binds future consumers).
- **Chosen by:** user ("Show them in each trader's view").

### D2: Invalid graphs fail at the planning seam

- **Choice:** Build the graph on request from a single immutable catalog. Reject duplicate IDs, dangling prerequisite IDs and cycles with `FormatException` before returning a graph. Keep an independent `QuestRewardIndex` and `countQuestGoalFlags` on the same catalog; neither builds a graph. Do not persist derived data or wire up a desktop caller here.
- **Rejected:** Build and validate the graph during a full catalog refresh. A cycle would then prevent refreshing unrelated prices, items and task facts.
- **Reversal cost:** Medium. Moving failure to refresh changes catalog availability for all callers.
- **Important:** yes (binds failure behavior across modules).
- **Chosen by:** user ("Error in planning only").

### D3: Add optional reward lists to format 1

- **Choice:** Keep `startItemRewards` and `finishItemRewards` as independent nullable lists on `CatalogTask`, each holding immutable item IDs and nullable quantities. Read the existing REST `startRewards.items` and `finishRewards.items` (`packages/blackgrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:2-4`: rows of `item` ID and `count`, with stock unlocks in a separate `offerUnlock` list). A missing or malformed item list, including an unusable item ID, makes that phase unknown; it does not erase the other phase. A valid nonblank ID with no positive whole quantity remains searchable with unknown quantity. Preserve repeated grants in the catalog and deduplicate quest hits per item. Do not resolve IDs against the item catalog or interpret stock unlocks as grants. Omit unknown reward lists to keep the additive fields optional; old snapshots load both as unknown.
- **Rejected:** Reject a refresh on malformed new reward facts. It would discard otherwise useful mode data on a bad optional field.
- **Reversal cost:** Medium. The snapshot format and interpretation of missing rewards become shared.
- **Important:** yes (binds stored format and search).
- **Chosen by:** user ("Mark it unknown, keep the rest").

### D4: Record the shared contract

- **Choice:** Record D1–D3 in ADR-0053, extending ADR-0042 and ADR-0043, with no supersession.
- **Rejected:** Keep the decisions only in these capability specs. The graph failure seam and the existing catalog availability policy need to be read together when adding the tree, suggestions and goal rules.
- **Reversal cost:** Low. A later architectural choice can extend or supersede the ADR.
- **Important:** yes (binds later changes).
- **Chosen by:** user ("Yes, an ADR").

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Item rewards | Start and finish item grants, phase and count kept | Finish only | Medium | yes | user |
| S2 | Frozen proof | All quests in all three modes, compact projection | Existing excerpts alone | Low | yes | user |
| S3 | Goal counts | Required, not required and unchecked only | Finished counts now | Medium | yes | user |
| S4 | Reviewer route | Claude CLI; order `claude`, `omp` | Subagent or Codex | Low | yes | user |
| D1 | Graph queries | Trader views with foreign prerequisites, full path, direct unlocks | Trader graphs without cross edges; transitive unlocks | Medium | yes | user |
| D2 | Failure | On-request graph rejection, other catalog readers unaffected | Reject catalog refresh | Medium | yes | user |
| D3 | Rewards compatibility | Optional per-phase facts in format 1 | Reject refresh on bad rewards | Medium | yes | user |
| D4 | Durable ownership | ADR-0053 extends ADR-0042/0043 | Specs alone | Low | yes | user |

## Assumptions

- **A1:** The full projection is about 250–280 KB per mode, estimated at planning from a capture not in the repository. No decision or task depends on this estimate; the fixture manifest records the actual counts and digests.

## Carried constraints

- **C1:** An edge lives in the view of its dependent's trader, and a foreign prerequisite remains visible in that view. Kind: invariant. Destination: spec: specs/quest-planning/spec.md → Requirement: Trader views preserve prerequisite edges
- **C2:** A path traces known prerequisites; it cannot decide current availability. Kind: deliberate gap. Destination: spec: specs/quest-planning/spec.md → Requirement: Unlock paths list the full known chain
- **C3:** Invalid graph data fails only at the independent planning seam; do not drop edges or make graph validation a refresh gate. Kind: rejected alternative. Destination: ADR 0053
- **C4:** No separate persistence or refresh request, and no format bump for new reward facts. Kind: invariant. Destination: ADR 0053
- **C5:** Required, not required and unchecked are three counts for each flag; they do not use player completion state. Kind: deliberate gap. Destination: spec: specs/quest-planning/spec.md → Requirement: Unknown goal flags count as unchecked
- **C6:** Index item grants only, never stock unlocks; preserve duplicate grant facts but not duplicate matches. Kind: invariant. Destination: spec: specs/quest-planning/spec.md → Requirement: Item lookup finds all rewarding quests
- **C7:** Every mode's fixture covers its full source task set and does not rewrite source graph and reward facts. Kind: invariant. Destination: spec: specs/quest-planning/spec.md → Requirement: Frozen quest proofs cover every supported mode
- **C8:** Malformed or unusable reward facts make only that phase or quantity unknown and never reject a refresh. Kind: rejected alternative. Destination: spec: specs/task-catalog/spec.md → Requirement: Task item rewards retain phase and quantity
- **C9:** Reward item IDs are not resolved against the item catalog or treated as required references. Kind: invariant. Destination: ADR 0053
- **C10:** Direct unlock lookup reports immediate dependents only. Kind: rejected alternative. Destination: spec: specs/quest-planning/spec.md → Requirement: Direct unlock lookup retains statuses

## Diagrams (FULL)

T1: The new package queries share catalog input, not each other's results.

```mermaid
flowchart LR
    catalog[Mode catalog] --> graph[Prerequisite graph]
    catalog --> rewards[Item reward index]
    catalog --> flags[Goal flag counts]
    catalog --> availability[Existing availability rules]
```

T2: The stored reward state depends on whether the task input carries a known list.

```mermaid
flowchart LR
    absent[Phase missing or unusable] --> unknown[Unknown]
    old[Older format 1 task] --> unknown
    empty[Explicit empty list] --> none[No grants]
    rows[Known list with item IDs] --> keep[Ordered grants in format 1]
```

T4: Graph construction either returns the read-only planning interface or rejects the input.

```mermaid
flowchart LR
    input[Mode catalog] --> validate{IDs and DAG valid?}
    validate -->|Yes| queries[Trader views, paths, direct unlocks]
    validate -->|No| error[Planning FormatException]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Reward facts | Catalog parser or stored catalog decoder constructs each immutable value. The shared-objective rebuild (`CatalogTask._withObjectives`, `packages/blackgrid_progress/lib/src/progress_catalog_tasks.dart:36-56`, called at `packages/blackgrid_progress/lib/src/progress_catalog.dart:198-207`) must copy both reward lists. | Mode snapshot | Whole snapshot replacement | Existing downloaded tasks data, or its stored format 1 projection |
| Edges, adjacency and trader views | `QuestGraph` factory before publication | One graph for the supplied catalog | Consumer rebuilds with the replacement catalog; no shared cache | Catalog tasks and prerequisite rows |
| Item-to-quest index | `QuestRewardIndex` factory before publication | One index for the supplied catalog | Consumer rebuilds with the replacement catalog | Catalog item reward lists |
| Path and counts | The synchronous query computing the value | Query result | Recompute from the chosen graph or catalog | Input graph or catalog; no writes to it |
| Frozen proof files | The reviewed fixture capture | Until deliberately replaced with new coverage evidence | A deliberate full projection capture updates provenance and digests | Recorded per-mode source body and committed projection, not live data at test time |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Wire reward parse | Unknown phase or quantity, as specified; unrelated catalog facts stay usable | A later source refresh can supply known values | Yes | Rules callers see the nullable facts |
| Stored decode | Missing fields load as unknown; malformed stored fields keep the existing corrupt optional block behavior (`lib/domain/catalog.dart:539-554`) | Existing successful mode refresh replaces the snapshot | Yes | Catalog reader sees whether the optional block is available |
| Graph build | No partial result; error names duplicate or missing ID or indicates a cycle | Caller can keep other catalog queries and retry with a fresh catalog | Yes; retrying identical input gives the same failure | Planning caller receives the exception |
| Fixture proof | Missing provenance, missing tasks or a changed projection fails a test | Restore the fixture or regenerate the complete capture and verify the new manifest | Yes | Offline suite and CI report the mode and failed assertion |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Reward catalog decode and stored extension | `O(V+R)` for `V` tasks and `R` reward rows; retains only IDs and quantities | No extra cap or network request; the decoder finishes with the catalog input | None added | Parsing and storage scale with task and reward counts |
| Mode graph and build scratch | `O(V+E)` for `V` tasks and `E` prerequisite rows; one edge value per row, with references in both directions and the dependent's view | One linear ID/edge validation and topological pass before publication | None; synchronous | Memory and work scale linearly; iterative cycle check avoids stack growth |
| Unlock path | `O(Vr+Er)` for reachable tasks and edges; iterative traversal, no transitive cache | Visit each reachable task once | None; synchronous | Larger chains use a proportional heap stack; do not use Dart recursion |
| Reward index and flags | `O(V+R)` to build the index; space for distinct quest-item pairs; counts use one task pass and constant output | A lookup returns the stored read-only match list, or empty | None; synchronous | Index grows with distinct pairs; counts scale with catalog size |
| Fixture read | One projection per mode (size estimate A1); tests read files locally | Scope is the frozen full modes, not a live or expanding history | Default test hang guard only | Production never reads the fixtures. A deliberate recapture changes bytes and digest together |

## Flow & State Gaps (FULL)

- Construct the graph and each index in local working collections and expose only frozen results. No shared mutations, in-flight ownership or out-of-order callbacks enter the new module.
- Validate duplicate task IDs before indexing edges and reject unresolved prerequisites as each edge is added. Check for a cycle independently of prerequisite statuses. Walk known paths in prerequisite row order with an explicit stack and visited state. Put each task before any dependent visited through it. A catalog with unknown prerequisite lists yields only a known partial chain and names those unknown lists.
- Use `null` as the view key for catalogs constructed with an unassigned task. A missing trader view is empty; an absent quest has no path and no direct unlocks. Repeated prerequisite rows remain distinct edges because their accepted statuses can differ.
- The package receives a mode-scoped input with no ambient mode or progress. A caller replacing the snapshot also replaces any graph and index it built from it. A restart restores only catalog facts; no derived state requires recovery.
- Freeze with the same `data.tasks` keyed wire shape and source order as the existing excerpt, separately from it. Retain each task's ID, trader, normalized name, prerequisite rows and flags; keep both `items` lists' item IDs and counts, plus the objective IDs and types needed to parse the projected tasks. Drop unrelated fields, not task or reward rows; do not invent missing facts. Record per-mode URL, UTC fetch date, original task count, raw body SHA-256 and projection SHA-256. The raw body is not committed, so its digest is provenance, not an offline check. The package tests use the workspace's `crypto` as a dev dependency to verify projection digests over UTF-8 with canonical LF, so Windows checkout conversion does not change a digest.
- The fixture tests compare all graph and reward results to expectations read independently from the frozen wire, and compare every path to a separate reachability calculation. A fixture test uses an independent cycle check; synthetic cases cover missing flags, malformed rewards and invalid graph structure without modifying a captured fact.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Duplicate, missing-reference and DAG guards at graph construction | Yes | Stored and hand-built catalogs can bypass wire reference checks; a cycle has no valid prerequisite order | None while this query promises full paths |
| Reverse adjacency and item index | Yes | Callers repeatedly ask for direct unlocks and rewards, not a scan of every task per request | A caller needs a different search contract, such as a name lookup |
| Persisted graph, transitive-closure cache and automatic graph repair | No | Read-only mode snapshots can rebuild compact indexes. Repair drops source truth and makes the chain unsafe to use | Measured cost on a real planning caller could justify cached query results, not silent repair |
| Fixture digest check | Yes | Detects a wire projection edited without recapture; the previous excerpt and its tests stay intact | None while fixture provenance is part of the offline proof |
| New request, worker or refresh retry | No | Rewards and edges are in the current task body (`packages/blackgrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:2-4`); new background work is not needed | A future contract requires an additional dataset |

## Risks / Trade-offs

- A future source cycle blocks graph queries for that mode. Other catalog queries remain usable, and the graph caller gets an explicit failure rather than a misleading path.
- Source flags may all be false or lack examples of an unknown flag. Fixture expectations assert what the source supplied; synthetic inputs distinguish all three values for both goals.
- Reward phase a user has not yet reached is still discoverable by ID. The phase is retained for the future UI; lookup is not a claim that the player can collect it now.

## ADRs

- **In force, constraining this change:** ADR-0042 (portable catalog and compatible snapshot block) and ADR-0043 (availability stays a separate checked/unchecked projection).
- **To record during apply:** ADR-0053, *Quest planning derives from a mode catalog*, extending both.
