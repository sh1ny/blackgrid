# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | `AppServices` selects `LiveMapDataController`, receives `MapController` artwork changes, and wires marker publication back to it (`lib/application/app_services.dart:185-191`, `419-425`, `502-510`). |
| T2 State | Yes | The admission bug changes which of the four existing marker source states can be reached (`lib/application/live_map_data_controller.dart:12-13`, `125-172`, `271-279`). No data format changes. |
| T3 Concurrency | Yes | Cache read and normalization, automatic refresh, and artwork rebinding can overlap (`lib/application/live_map_data_controller.dart:147-173`, `190-212`, `246-272`). |
| T4 Boundaries | Yes | The existing bounded live-data HTTP path becomes reachable before artwork installation (`lib/application/live_map_data_controller.dart:229-255`, `docs/adr/0035-live-map-data.md:15-20`). Request protocol is unchanged. |
| T5 Volume | No | The change adds no collection, queue or materialized copy. It makes the existing bounded refresh reachable before installation. |
| T6 Risk | No | This restores availability; explicit download admission and local artwork integrity remain as specified (`docs/adr/0063-ship-map-download-plans-not-artwork.md:14-18`). |

TIER: FULL

## Context

The release includes prepared metadata but not art (`docs/adr/0063-ship-map-download-plans-not-artwork.md:14-18`). `MapController` loads the pack before binding the selection; `unavailable` is a selected-map/artwork predicate, separate from `packLoadFailure` (`lib/application/map_controller.dart:163-169`, `196-212`). `AppServices._selectLiveMapMode` treats either as a pack failure (`lib/application/app_services.dart:502-510`). `LiveMapDataController` reports `unavailable` and returns before reading cache or starting refresh, and both its manual entry point and the Settings action reject that status (`lib/application/live_map_data_controller.dart:125-149`, `172-173`, `229-237`; `lib/ui/settings/settings_page.dart:458-466`).

The runtime installer resolves a local generation before calling `replaceArtwork` (`lib/application/runtime_map_artwork_controller.dart:178-204`). The existing map handoff keeps the active live inventory, replacing only an old bundled inventory and positioning it against the new record (`lib/application/map_controller.dart:284-330`, `379-398`). `AppServices` forwards the new artwork generation to the marker controller; unchanged bindings keep the existing status, while changed bindings rederive locally for the active selection (`lib/application/app_services.dart:419-425`; `lib/application/live_map_data_controller.dart:175-212`). The current false-unavailable state blocks this rebind as well (`lib/application/live_map_data_controller.dart:179-186`).

## Decisions

### D1: Admit marker data from prepared metadata only

- **Choice:** Pass `maps.pack` and `maps.packLoadFailure` to the marker controller without translating `maps.unavailable`. Keep the existing verified artwork handoff and marker rebind.
- **Rejected:** Reselect marker data on artwork installation. That would reset status, still leave the first-run window without marker data unless admission is independently fixed, and can start an unnecessary refresh (`lib/application/live_map_data_controller.dart:125-149`, `172-173`).
- **Reversal cost:** Low; existing controller calls and stored data stay unchanged.
- **Important:** Yes; users can refresh markers without artwork and get the correct markers on first install without another request.
- **Chosen by:** user (item 310).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Release fix scope | Marker data independent of artwork | Wait for Download maps | Low | Yes | User |
| D1 | Runtime admission and handoff | Metadata pack only; reuse verified handoff | Reselect/reload markers on install | Low | Yes | User |

## Assumptions

None.

## Carried constraints

- **C1:** With a usable metadata pack and known mode, artwork availability never gates the marker cache or refresh. Marker data never makes missing artwork appear present. Kind: invariant. Destination: spec: specs/runtime-map-data/spec.md → Requirement: Last-good data and honest fallback.
- **C2:** Artwork installation does not restart marker selection or request new marker data. Kind: invariant. Destination: spec: specs/runtime-map-data/spec.md → Requirement: Last-good data and honest fallback.

## Diagrams (FULL)

T1/T4 — composition and existing I/O boundaries:

```mermaid
flowchart LR
  Metadata[Shipped metadata pack] --> MapController
  Verified[Verified local artwork] --> MapController
  MapController -->|pack or load failure| AppServices
  AppServices -->|mode select and artwork rebind| LiveMapDataController
  LiveMapDataController <-->|last-good sources| Cache[(Profile database)]
  LiveMapDataController <-->|bounded refresh| Data[Marker data host]
  LiveMapDataController -->|active marker inventories| MapController
```

T2 — selection states, irrespective of artwork:

```mermaid
stateDiagram-v2
  [*] --> Selecting
  Selecting --> Unavailable: metadata missing or failed
  Selecting --> Bundled: metadata usable
  Bundled --> Cached: usable cache for known mode
  Bundled --> Refreshed: successful refresh
  Cached --> Refreshed: successful refresh
  Cached --> Cached: refresh failed
  Refreshed --> Refreshed: recheck or refresh failed
```

T3 — starting without artwork and later installing it:

```mermaid
sequenceDiagram
  AppServices->>LiveMapDataController: Select known mode with prepared metadata
  LiveMapDataController->>MapController: Publish usable cached markers, if present
  LiveMapDataController->>Data host: Start or join existing background refresh
  Verified installer->>MapController: Hand off verified artwork
  MapController->>AppServices: Notify artwork generation change
  AppServices->>LiveMapDataController: Rebind if geometry bindings differ
  LiveMapDataController->>MapController: Publish current mode's normalized markers
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Prepared metadata and current verified artwork record | `MapController` | Map controller | Pack load, verified artwork publication | Current pack records (`lib/application/map_controller.dart:196-212`, `284-311`) |
| Selected mode marker source, refresh and binding | `LiveMapDataController` | App service | Mode selection and artwork generation handoff | Controller state; cached source bodies are durable (`lib/application/live_map_data_controller.dart:97-110`, `125-145`, `187-204`, `266-279`) |
| Published marker inventory | `MapController` via marker publisher | Until next publication | Publication replaces inventory; verified artwork rebinds positions | Active inventories (`lib/application/map_controller.dart:284-311`, `448-467`) |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Prepared pack | Marker-data status unavailable; no cache read or refresh | A usable prepared pack on next initialization | No new retry | Map shows the metadata error; Settings reports unavailable (`lib/application/map_controller.dart:196-219`; `lib/ui/settings/settings_page.dart:425-432`) |
| Marker read or refresh | Retain usable cached markers, else bundled markers; report failure | Next mode activation or manual refresh | Existing same-mode join | Settings (`lib/application/live_map_data_controller.dart:147-172`, `229-243`, `283-287`; `lib/ui/settings/settings_page.dart:450-467`) |
| Artwork resolution or scene handoff | Retain prior usable artwork or stay unavailable; marker data remains independent | Existing explicit download action | Existing verified replacement only | Map availability and artwork progress (`lib/application/map_controller.dart:163-169`, `828-841`; `lib/application/runtime_map_artwork_controller.dart:200-217`) |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Live sources and cached snapshot | Existing six datasets and one durable snapshot per mode; 16 MiB per request, 64 MiB total | Reject oversized acquisition and retain last-good | 30 s per request, 120 s total | Same caps; no added refresh loop or cache (`docs/adr/0035-live-map-data.md:15-20`) |
| Simultaneous refreshes and normalization | Existing same-mode join; no new work per artwork-only notification | Join current refresh; the existing selection fence decides what may publish | Existing acquisition timeout; local normalization unchanged | No extra requests when more artwork is installed (`lib/application/live_map_data_controller.dart:179-198`, `229-255`) |
| Artwork preparation and file storage | Unchanged; release-pinned inventory and profile limits | Existing admission rules | Unchanged | Independent of marker data (`openspec/architecture.md:173`; `docs/adr/0063-ship-map-download-plans-not-artwork.md:14-18`) |

## Flow & State Gaps (FULL)

- Artifact install can complete before, during, or after the marker refresh. Same bindings use the already-published markers or the pending result. Changed bindings use existing selection and publication fences; a pending successful refresh normalizes against the current bindings before publishing (`lib/application/live_map_data_controller.dart:179-212`, `246-279`).
- Mode change leaves a late former mode result fenced out of display. App shutdown cancels or drains existing marker work; restart reads the last-good cache even if no valid artwork has been installed (`lib/application/live_map_data_controller.dart:246-279`, `316-323`).
- A test with a downloaded-art pack and no local generation should verify that successful marker refresh never marks the artwork available. The same-mode handoff test should assert usable non-bundled markers on the installed map, an unchanged selected mode, and no new marker request. Use a held response or observed controller state to verify ordering, not a delay.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Use prepared metadata as the only marker-data admission gate | Yes | The artwork predicate demonstrably rejects valid metadata on the default startup path. | None within the current contract. |
| Reselect mode, introduce artwork listeners, or request a marker refresh on installation | No | Existing artwork generation notification and rebinding already cover the handoff; reselection would have to undo the duplicate refresh it introduces. | Offline regression showing a real handoff gap not covered by the current lifecycle. |
| Decouple availability with a new state type, cache or adapter | No | Map and marker controllers already represent their respective states. | A new distinct policy that the controllers cannot represent. |

## Risks / Trade-offs

- Refresh now runs before the first artwork download for known modes. Preserve the existing unknown-mode and metadata-load-failure gates so neither missing authority starts a request.
- A synthetic handoff cannot prove the full download and rendering of all 13 production maps. The milestone owner check remains separate, and installer verification is unchanged.

## ADRs

- **In force, constraining this change:** ADR-0035, ADR-0062 as amended by ADR-0063.
- **To record during apply:** None. This restores the independence those ADRs already require.
