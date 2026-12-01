# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | `AppServices` wires Map to Alerts (`lib/application/app_services.dart:143-154`); this change replaces the callback with a directed subscription. |
| T2 State | No | The existing waiting flag and map ID (`lib/application/alerts_controller.dart:144-147`) suffice. No new state or cache. |
| T3 Concurrency | Yes | The inventory becomes available after an asynchronous pack load (`lib/application/map_controller.dart:162-175`). |
| T4 Boundaries | Yes | A shared Dart interface replaces the callback (`lib/application/alerts_controller.dart:105-117`). No external format changes. |
| T5 Volume | No | The lookup walks a single prepared or published inventory (`lib/application/map_controller.dart:91-95`); no growing history. |
| T6 Risk | No | No persistence, security or game interaction changes. |

TIER: FULL

## Context

- See [proposal.md](proposal.md) for user scope and approvals.
- `AppServices` reads the map inventory in a callback and hands it to a separate parser (`lib/application/app_services.dart:150-153`). That parser admits only `questObjectives` markers and reads both IDs from `details` (`lib/maps/quest_objective_refs.dart:8-17`). `MapMarkerMetadata` already reads those IDs (`lib/domain/map_marker_query.dart:23-27`).
- After binding the loaded pack, `MapController` requests a scene and notifies even without a viewport (`lib/application/map_controller.dart:170-175`, `lib/application/map_controller.dart:605-627`). Publishing live markers notifies after replacing the inventories (`lib/application/map_controller.dart:313-328`).
- Alert playback happens on map-known (`lib/application/alerts_controller.dart:372-395`). Source changes already clear the waiting note without playing the quest reminder (`lib/application/alerts_controller.dart:444-452`). Alerts are disposed before Map (`lib/application/app_services.dart:518-531`).
- Branch gate: the pinned Specwright 0.39.1 interface 3 binary found a clean Orca-created `bugfix/fix-quest-reminder-late-map-data` at the assigned `aabe36d0`. The clean-main gate could not create the already checked-out branch. Manual check: local and fetched main both lack an archive with this name; planning is repo-local. Kept the assigned branch and did not switch or create another branch.

## Decisions

### D1: Map owns the query and its notifications

- **Choice:** Give `MapController` a listenable quest-map interface. `AppServices` passes Maps directly to Alerts. The query accepts the queue's settings map ID, uses the active inventory regardless of the viewed map or filters, and obtains IDs from `MapMarkerMetadata`. Move `QuestObjectiveRef` to a neutral quest domain file. Delete the parser and the raw map-by-ID accessor that it used.
- **Rejected:** Pair the old callback with a separate notifier. That lets callers accidentally bind a query to the wrong notifier and leaves marker parsing outside its owner. Also rejected: bind or project the queued map just to get its IDs, since the queued map need not be the viewed map.
- **Reversal cost:** Low.
- **Important:** Yes; sets the shared controller interface.
- **Chosen by:** user for ownership and removal of the parser; agent for the interface shape, as delegated.

### D2: Keep map notifications out of timer planning

- **Choice:** Listen to Map with a callback that only rechecks a pending quest note. Share the existing clear-if-resolved logic with the other sources. Reuse the normal Map notification rather than adding another notifier or a cache.
- **Rejected:** Add Map to the general Alerts listener list. Viewport and presentation changes would then replan unrelated alerts. A new inventory-only notifier would avoid that too, but adds a lifetime and requires pairing its publications with the main controller's existing notifications.
- **Reversal cost:** Low.
- **Important:** No; preserves the existing trigger and timer behavior.
- **Chosen by:** agent.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Late map data | Clear note only | Play late | Low | Yes | Agent, delegated |
| D1 | Query ownership | Observable Map query | Separate callback and notifier; bind queued map | Low | Yes | User scope; agent interface |
| D2 | Notification handling | Quest-only callback | General Alerts callback; another notifier | Low | No | Agent |

## Assumptions

None.

## Carried constraints

- **C1:** Late data clears the note without replaying the missed reminder. Kind: invariant. Destination: spec: specs/audio-alerts/spec.md → Requirement: Quest items reminder fires once per queue for item objectives on the map.
- **C2:** An unavailable map returns `null`; an available map without quest objectives returns an empty iterable. The query uses the given map, not the viewed map or its filters. Only `questObjectives` markers with both IDs count. Published live markers take precedence over bundled markers, and a map omitted from a live publication is empty. Kind: invariant. Destination: doc comment: lib/application/map_controller.dart QuestMapSource.questObjectivesFor.
- **C3:** Map pack install, live marker publication, reinitialization and load failure notify `QuestMapSource` listeners regardless of scene or viewport state. Kind: invariant. Destination: doc comment: lib/application/map_controller.dart QuestMapSource.
- **C4:** Map notifications reach Alerts only through the quest-note recheck. They never join the general source listeners or run timer planning. Kind: rejected alternative. Destination: doc comment: lib/application/alerts_controller.dart _onQuestMapChanged.

## Diagrams (FULL)

```mermaid
flowchart LR
  AppServices -->|passes Map| AlertsController
  AppServices --> MapController
  MapController -->|notifies| AlertsController
```

```mermaid
sequenceDiagram
  participant Queue
  participant Alerts
  participant Map
  Queue->>Alerts: map-known
  Alerts->>Map: objectives for queued map
  Map-->>Alerts: unavailable
  Alerts->>Alerts: show waiting note
  Map->>Alerts: pack installed
  Alerts->>Map: objectives for queued map
  Map-->>Alerts: available objectives
  Alerts->>Alerts: clear note, no playback
```

```mermaid
flowchart LR
  Inventory -->|questObjectives category| Metadata[MapMarkerMetadata]
  Metadata -->|sourceId and questTaskId| Query[QuestMapSource]
  Query -->|nullable iterable| Reminder[Quest reminder]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Prepared pack and live inventory | MapController | Existing app lifetime | Rebuilt on accepted load or publication | Existing per-map inventory; no extra cache |
| Waiting flag and queued map ID | AlertsController | Existing controller lifetime | Set by map-known; clear only when the check is decidable | Existing fields |
| Map listener | AlertsController | Controller lifetime | Attached at construction; removed at disposal | Existing Map notifier |

## Failure & Visibility (FULL)

| Module | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| MapController | Pack stays unavailable or a marker lacks IDs | A later valid publication makes available maps queryable; incomplete markers are skipped | Yes, existing load path | Player still sees the waiting note while required data is absent |
| AlertsController | Catalog or active-mode progress is still unavailable when Map publishes | Existing catalog/progress listeners can clear the note later | Yes, no replay | Player sees the same waiting note until the check is decidable |

## Resource Bounds (FULL)

| Work | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Lookup | One map inventory per check; IDs derived only from quest objective markers, on iteration | Stop at the first qualifying objective or the end; no retained copies | No new async operation | Linear when all markers must be checked; pulling a result does not allocate a list |
| Map notifications | One subscription, synchronous | A notification does not run the query once the note clears; it never replans timers | None | Constant-time guard when not waiting |

## Flow & State Gaps (FULL)

- Pack first: the initial map-known check can already use the inventory. Queue first: the pack's publication checks the waiting note, without speaking. If progress or catalog still needs to load, its existing notification completes the check later.
- The query does not depend on a scene being ready. Existing generation checks decide which pack is installed and which notifications publish it (`lib/application/map_controller.dart:162-175`). Live markers take precedence; clearing a live publication falls back to bundled markers (`lib/application/map_controller.dart:91-95`, `lib/application/map_controller.dart:313-328`).
- A later map-known event still uses the existing queue and freshness rules. Restart restores no new alert state; disposal removes the map listener.
- Move the existing lookup and parser cases (`test/application/map_controller_test.dart:35-67`, `test/maps/quest_objective_refs_test.dart:18-42`) to the new query's tests before removing the old interfaces.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Connected query and notification | Yes | A silent publication is the reproduced failure; both operations belong to the same source. | None for this change. |
| Separate inventory notifier, cache, or retry | No | Existing publication is sufficient, and the reminder only examines one inventory when needed. | Measured repeat work attributable to waiting-note checks. |

## Risks / Trade-offs

- Map changes for pan, zoom and filters may also notify. They do not replan timers. The quest check runs only while waiting, and a lazy iterable avoids walking markers when catalog or progress is missing.

## ADRs

- **In force, constraining this change:** ADR-0002 uses `ChangeNotifier` controllers composed in `AppServices` and records that Map notifies on every pan or zoom. D2 keeps those notifications out of timer planning, and C3 preserves inventory notifications if Map later narrows its other notifications. ADR-0047 keeps audio behind the existing `AudioPort`; this change does not touch it.
- **To record during apply:** None. No external, durable or cross-process contract changes.
