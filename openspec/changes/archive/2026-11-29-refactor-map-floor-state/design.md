# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Modules | Yes | Domain selection, `MapController`, workspace and rail already form a call chain (`lib/domain/map_floors.dart:144-155`, `lib/application/map_controller.dart:549-567`, `lib/ui/map_workspace.dart:806-829`). |
| T2 State | Yes | The per-map selection and Auto stores and the current resolved floor move together (`lib/application/map_controller.dart:35-38`, `60-64`, `549-589`). |
| T3 Concurrency | Yes | The inventory load yields before binding, so a sample can land before the floor policy is available (`lib/application/map_controller.dart:159-174`, `435-447`). |
| T4 Boundaries | Yes | The shared floor-state interface changes; rendering still consumes selection and policy (`lib/maps/native_map_scene.dart:303-316`). |
| T5 Volume | No | The pack admits the fixed supported map set (`lib/maps/prepared_map_loader.dart:97-113`); the change keeps one floor state per visited map. |
| T6 Risk | No | The existing floor actions mutate memory and request scene resources, not stored user data (`lib/application/map_controller.dart:549-589`). |

TIER: FULL

## Context

- Loading the pack already preserves the latest position delivered while awaiting it. Bind classifies that position but restores or resets selection without applying Auto; the sample method also ignores an identical repeat (`lib/application/map_controller.dart:159-174`, `219-221`, `435-447`).
- Selecting a map clears position and heading evidence before the new binding (`lib/application/map_controller.dart:189-206`, `409-415`). Reinitializing clears retained floor selections but not manual Auto overrides (`lib/application/map_controller.dart:134-154`, `481-485`, `549-567`).
- `MapFloorPolicy.floorForPosition` uses the prepared X/Z/height extents and returns base for a known unmatched position; `_bindMarkers` currently adds explicit-owner precedence at the projection (`lib/domain/map_floors.dart:27-39`, `117-141`; `lib/application/map_controller.dart:235-253`). Explicit bundled owner IDs are checked as valid layers on admission (`lib/maps/prepared_map.dart:398-409`).
- The workspace handles floor keys and step destinations; the rail currently receives three separate floor values (`lib/ui/map_workspace.dart:522-573`, `811-829`).
- Manual and Auto selection changes drop the prior scene and invalidate marker/label projections only when the selected overlays change (`lib/application/map_controller.dart:576-589`). Scene matching also compares selected overlays and the policy identity (`lib/maps/native_map_scene.dart:303-316`, `410-412`).
- Branch gate: code and planning share this worktree. The pinned `sw` 0.39.1 (interface 3) reported a clean Orca-created `feat/refactor-map-floor-state`, not `main`; local `main` was three commits behind the fenced fetch of `origin/main`. Under the approved manual gate, the empty branch was fast-forwarded to `060cbe37` before scaffolding. No change of this name was archived on that tip. The pinned binary was already available; no installation or shared setting changed.

## Decisions

### D1: Keep floor transitions in a pure per-map state

- **Choice:** `MapFloorState` in `lib/domain/map_floors.dart` owns the immutable selection, Auto intent and resolved floor. Its transitions apply a sample, set Auto, and make manual toggle or single-floor choices. A valid manual choice turns Auto off even if the visible floors stay the same. Keep `MapFloorSelection` as the existing visibility value for rendering; reuse it when the visible floor set does not change. `MapController` stores one state per map, exposes the active state, and retains position and heading for player projection and pre-bind replay. Workspace and rail read the state; the compiled `floorRailPreview` uses the same transitions without changing its controls, focus or visuals (`lib/ui/map_floor_rail.dart:847-875`). The controller invalidates scene and projections for selection changes within a bound policy, not merely a new status.
- **Rejected:** Move the controller and all scene dependencies into the domain, or keep Auto and floor evidence as controller-side maps, because the former would import side effects and the latter would leave independent floor authorities.
- **Reversal cost:** low; all data is in memory.
- **Important:** yes (state ownership across the map modules).
- **Chosen by:** user.

### D2: Feed the current sample through the transition before the first scene demand

- **Choice:** At bind, apply the selected map's latest admitted position through the same floor transition used for an ordinary sample. `initialize` binds after its inventory generation check (`lib/application/map_controller.dart:169-173`); `selectPersistedMap` synchronously binds against the installed pack, which can still be the prior pack during reinitialization (`lib/application/map_controller.dart:140-158`, `189-206`). Clear evidence on a selection change as before. Preserve manual Auto intent across map visits and reinitialization; reset selection and evidence on reinitialization. Reuse a stored selection only under the identical bound policy. A different policy carries forward only Auto intent, not selection or resolved evidence.
- **Rejected:** Wait for a duplicate sample or issue a second floor update after requesting the scene; they can display the wrong floor or load resources for it first.
- **Reversal cost:** low.
- **Important:** yes (changes the floor shown after binding).
- **Chosen by:** user.

### D3: Give marker ownership one entry point

- **Choice:** Resolve the explicit layer ID first in `MapFloorPolicy.floorIdForMarker`; otherwise use the existing shared position classifier. Keep activation bands, unknown-floor visibility, pack admission and label rules unchanged. Remove `overlays`, `selectableFloors`, `followPosition` and the public `select` (no external production caller). Absorb the latter's existing behavior into `toggle`: add the inactive overlay to the others on additive maps and replace the active overlay on exclusive maps (`lib/domain/map_floors.dart:157-169`, `195-210`). Migrate test callers to the supported floor list and transitions.
- **Rejected:** Recompute floor ownership independently in each marker projection or store it in the marker DTO, which can diverge from the loaded pack's policy.
- **Reversal cost:** low.
- **Important:** yes (shared ownership contract).
- **Chosen by:** user.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Floor state and early positions | One domain state per map; replay early Auto | Patch load only | Low | Yes | User |
| S2 | Marker ownership | One explicit-first rule | Consumer-specific decisions | Low | Yes | User |
| S3 | Floor keys and focus | Keep current ownership | Move them now | Low | Yes | User |
| D1 | Floor transitions | Pure state and immutable rendering selection | Move side effects or retain split state | Low | Yes | User |
| D2 | Bind | Apply admitted sample before scene demand | Wait for a repeat or update after demand | Low | Yes | User |
| D3 | Marker classification | Explicit owner, else shared spatial result | Caller logic or persisted inference | Low | Yes | User |

## Assumptions

None.

## Carried constraints

- **C1:** Resolved player floor is evidence, not selection; it is updated even when Auto is off. Kind: invariant. Destination: doc comment: `lib/domain/map_floors.dart` `MapFloorState.playerFloor`.
- **C2:** Bind applies the latest selected-map position before the first scene demand. Kind: invariant. Destination: doc comment: `lib/application/map_controller.dart` `_bindSelectedMap`.
- **C3:** Explicit marker layer ownership wins over spatial inference. Kind: invariant. Destination: doc comment: `lib/domain/map_floors.dart` `MapFloorPolicy.floorIdForMarker`.
- **C4:** Revisits retain selection and Auto intent but not player floor evidence; reinitialization retains only Auto intent. Kind: invariant. Destination: doc comment: `lib/application/map_controller.dart` `MapController`.
- **C5:** Within a bound policy, status-only changes do not invalidate scene art, marker hits, popups or labels. A visibility change installs the selection before invalidating affected consumers. Kind: invariant. Destination: doc comment: `lib/application/map_controller.dart` `_setFloorState`.

## Diagrams (FULL)

### T1 — Map module relationships

```mermaid
flowchart LR
  Workspace -->|commands| Controller
  Controller -->|transitions| FloorState
  Controller -->|active snapshot| Workspace
  Workspace -->|same snapshot and callbacks| Rail
  Controller -->|immutable selection| Scene
```

### T2 — Auto intent and evidence

```mermaid
stateDiagram-v2
  [*] --> Waiting: bind without resolved floor
  Waiting --> Following: usable sample / select its floor
  Following --> Waiting: unresolved sample / keep selection
  Waiting --> Off: manual floor or disable Auto
  Following --> Off: manual floor or disable Auto
  Off --> Off: sample updates resolved floor only
  Off --> Waiting: enable Auto without resolved floor
  Off --> Following: enable Auto with resolved floor / select it
```

### T3 — Early sample

```mermaid
sequenceDiagram
  participant Source as Sample source
  participant C as MapController
  participant L as Pack loader
  participant S as Scene owner
  C->>L: load pack
  Source->>C: position for selected map
  Note over C: Replace latest position
  L-->>C: current pack returns
  C->>C: bind state and apply latest position
  C->>S: request scene with final selection
```

### T4 — Shared floor classification

```mermaid
flowchart LR
  Marker --> Explicit{Explicit floor ID?}
  Explicit -->|yes| MarkerOwner[Marker owner]
  Explicit -->|no| Classify[Prepared spatial classifier]
  Sample --> Classify
  Classify -->|marker| MarkerOwner
  Classify -->|player| Resolved[Resolved player floor]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Floor selection, Auto intent, resolved floor | `MapController` replaces immutable `MapFloorState` values | Visited maps in this controller | Reset selection and evidence on reinitialize; clear resolved evidence when leaving a map; preserve intent | One entry keyed by map ID; no parallel Auto map or resolved-floor field |
| Latest position and heading | `MapController` | Current map selection | Replaced by incoming sample, cleared by initialization and map switch | Existing controller evidence fields; no pending sample queue |
| Floor order, extents and layer owners | Prepared pack | Accepted pack | New loaded policy on pack replacement | `MapFloorPolicy` from selected `PreparedMap` |
| Scene and projections | `MapController` and its existing resource owner | Current demand | Within one bound policy, floor-state updates invalidate only on a visibility change; map, viewport and other invalidations are unchanged. Current generations fence async results. | Existing demand and snapshots |
| Floor key routing, focus, collapse and toast | Existing workspace/rail | Mounted widgets | Unchanged | Existing UI state |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Floor state | Missing height resolves no player floor; keep selection. Invalid manual IDs keep the existing argument error before changing Auto. | A usable sample or valid command | Yes | Rail status or calling code |
| Pack and scene | The inventory continuation checks its generation before binding (`lib/application/map_controller.dart:169-173`); superseded scene success and failure cannot publish (`619-639`). Synchronous selection uses the installed pack (`189-206`). Keep existing load errors (`175-180`, `636-640`). | A later successful load or scene demand, where the existing loader and controller permit one | No new retry behavior | Map error UI |
| Workspace / rail | No bound state means no rail; focus and absence handling stay in place (`lib/ui/map_workspace.dart:500-519`). | Next valid bind | Yes | Player |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Floor-state map | At most one entry per supported map ID | Replace same map's state | None | Repeated visits add no entries |
| Latest position | One | Replace or clear | None | No accumulation |
| Position inference | Read prepared extents of one map per sample or unassigned marker | Return one floor or unresolved | None | No extra classification pass or retained data |
| Floor visibility snapshots | One current per map, plus any already referenced by existing scene demand | Reuse selection when it does not change | Existing scene behavior | Auto status and same-floor samples do not create scene demand |

## Flow & State Gaps (FULL)

- A sample before binding updates the current evidence slot. A later sample replaces it; a clear or map selection change invalidates it. The inventory continuation reads it after its generation check; a synchronous selection change binds from the installed pack. Either path reuses prior selection and resolved evidence only under the identical policy; a policy change retains only Auto intent.
- Bind updates state before the scene request and before publishing the new map. An unresolved sample does not move selection. Auto off still shows the resolved floor and does not change visibility.
- On return to a map, retain selection and Auto intent without surfacing the previous visit's evidence. A restarted controller keeps no floor state.
- Marker refresh applies the same ownership rule as bundled markers; it does not rebuild floor state or change the pack's extents.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| One immutable state per map | Yes | A position arriving during load currently updates only one of the split floor values; keep all transitions together. | A new ownership requirement beyond Map. |
| Bind-time replay | Yes | Load yields before classification and a repeat can be deduplicated; use the existing evidence slot. | A new source with its own map and sample ordering contract. |
| Pending queue, retry or new generation | No | Latest value and existing generation/selection fences cover the observed ordering. | Evidence of an event history requirement or a new asynchronous floor writer. |
| Persist or migrate floor state | No | Session behavior already lives in memory; the owner requested no persistence change. | A separately approved preference change. |

## Risks / Trade-offs

- Changing player evidence could trigger needless artwork reloads. Keep the visibility value stable for no-op selections and test scene/label and popup behavior through existing consumers.
- Hold the pack load with a completer and set a viewport. Send two positions that select different floors; assert the first artwork demand is for the latest floor and no base-only demand is issued. Switch during the held load to a map where the old coordinates would match a non-base floor; assert no old evidence or floor leaks. Also cover a final cleared or unresolved sample and retained Auto-off during reinitialization. Keep other transition permutations in domain tests.

## ADRs

- **In force, constraining this change:** ADR-0050 (pack-owned floor extents; explicit marker ownership wins), ADR-0052 (prepared navigation order and explicit base), ADR-0029 (proposal release notes).
- **To record during apply:** None. The module cutover implements the existing map ownership rules without changing pack or cross-domain contracts.
