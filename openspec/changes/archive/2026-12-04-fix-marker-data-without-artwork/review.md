# Review

## Metadata

- **Round:** 1
- **Prior round:** none
- **Reviewer:** fresh-context subagent (Claude Code, claude-opus-5-5)
- **Reviewed:** `openspec/changes/fix-marker-data-without-artwork/{proposal.md, specs/runtime-map-data/spec.md, design.md}`; `lib/application/app_services.dart` (185-191, 388-511); `lib/application/live_map_data_controller.dart` (whole); `lib/application/map_controller.dart` (100-470, 820-843); `lib/application/runtime_map_artwork_controller.dart` (72-91, 173-218); `lib/maps/prepared_map.dart` (85-116, 440-505); `lib/ui/settings/settings_page.dart` (419-470); `openspec/architecture.md` (170-174); `docs/adr/0035-live-map-data.md`; `docs/adr/0063-ship-map-download-plans-not-artwork.md`; existing tests `test/application/app_services_refresh_test.dart` (502-536), `test/ui/settings_page_test.dart` (867-884); checklist `openspec/schemas/specwright/schema.yaml` (review), template `openspec/schemas/specwright/templates/review.md`. Skills named: `dart-add-unit-test`, `dart-run-static-analysis`, `dart-write-documentation`, `dart-use-pattern-matching`.

## Findings

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

1. **The blocker also hits returning profiles, depending on timing. Cover that in the regression tests.**
   - **What happens:** `AppServices.initialize` starts `artwork.open()` without awaiting it (`lib/application/app_services.dart:400`). Saved artwork is then resolved one map at a time through `replaceArtwork` (`lib/application/runtime_map_artwork_controller.dart:74-91`, `200`). Meanwhile the first `_selectLiveMapMode` runs from `_syncMapSession` after `history.load()` and `mapSession.initialize()` (`app_services.dart:405-407`, `456`).
   - **Consequence:** On a profile that already has verified artwork, `maps.unavailable` can still be true when the mode is selected. Today that marks marker data unavailable until the next mode change, the same symptom as the blocker but intermittent.
   - **The design already fixes this:** D1 stops translating `maps.unavailable`, so no design change is needed.
   - **Test suggestion:** In Flow & State Gaps, add one deterministic test. Hold the saved-artwork resolution until after mode selection. Then assert that the cache is read, refresh is reachable, and no extra request is made when the artwork binds.
   - The proposal's "On a new profile" understates the affected users. That wording could also be fixed in Release Notes only, which does not void this verdict.

2. **Out of scope, for issue triage only:** An unsupported or unknown persisted map id also makes `maps.unavailable` true (`lib/application/map_controller.dart:163-166`, where `_preparedMap == null`). After D1 this case also admits marker data. That is consistent with C1 and ADR-0035 ("Missing supported metadata maps have empty markers"). It is not a regression, but nothing currently tests it.

**Verification notes (no finding):**
- **The fix itself:** `_selectLiveMapMode` is the only place that turns `maps.unavailable` into a `packFailure` (`app_services.dart:502-511`). `selectMode`, `rebindArtwork` and `refresh` all gate on `LiveMapDataSource.unavailable` (`live_map_data_controller.dart:130-143`, `181-186`, `232-237`), and Settings disables the action on the same value (`settings_page.dart:458-464`). Removing the translation is enough to fix the blocker.
- **Metadata-failure paths still gated:** a null pack or `packLoadFailure` still produces `unavailable` with no request, and `app_services_refresh_test.dart:502-536` still covers it.
- **Artwork admission is not weakened:**
  - `unavailable`/`_canReadArtwork` stays solely in `MapController` (`map_controller.dart:163-169`).
  - `publishMarkers` touches only `_activeMarkerInventories` and `_markerPositions`, never artwork records (`448-468`).
  - The installer path (`runtime_map_artwork_controller.dart:179-217`) is untouched.
  - This matches ADR-0063 ("Draw only verified local artwork… Marker refresh remains independent").
- **Handoff claim:**
  - `PreparedMapPack.liveMapBindings` comes only from metadata (`sourceKey`, `liveMapCalibration`; `prepared_map.dart:106-114`, `458-476`), so artwork-less records already produce marker inventories for every map.
  - `_publishArtworkRecord` drops only an inventory identical to the bundled markers (`map_controller.dart:286-291`). `_finishArtwork` then re-projects the retained live inventory against the new record (`320-325`, `379-399`).
  - When the bindings are unchanged, `rebindArtwork` returns without any request (`live_map_data_controller.dart:184`). A pending refresh rebuilds against changed bindings before it publishes (`259-265`).
  - Taken together, C2 holds with no new mechanism.
- **Resource bounds:** no new queue or loop is added. The same-mode join (`238-239`) and ADR-0035's caps still apply.
- **Spec scenarios:** each is assertable offline (request counts, `state.source`, `maps.unavailable`, marker inventory). The failure scenarios "Broken bundle" and "Old cache and failure" are kept.
- **Design citations:** all re-read and all support their claims.

## Verdict

VERDICT: APPROVE

## Required Changes

CHANGES_APPLIED: n/a

## Rebuttals