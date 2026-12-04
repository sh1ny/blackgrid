# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | No | The compatibility test will build its own baseline instead of requesting unrelated artifacts from the same test helper (`test/maps/artwork_compatibility_test.dart:40-45`, `test/support/map_preparation_fixtures.dart:48-65`). No production component changes. |
| T2 State | No | Keep the test's private temp directory and disposable pack promotion (`test/maps/artwork_compatibility_test.dart:32-38,104-108`). No new state or cache. |
| T3 Concurrency | No | Keep the awaited sequence of check, refresh and renewal (`test/maps/artwork_compatibility_test.dart:109-113,132-140,175-187`); the hang guard belongs to the test runner. |
| T4 Boundaries | No | Existing pack verification and rebuild still require the supported map identities (`tool/maps/pack.dart:990-993,1515-1524`). No change to pack schema, integrity checks or production APIs. |
| T5 Volume | No | Fixed synthetic map inventory (`test/support/map_preparation_fixtures.dart:425-427`) and fixed 16 by 16 grids (`lib/maps/artwork_prepare.dart:345-351`). The test will materialize fewer grids; each retained grid remains complete. |
| T6 Risk | No | Promotion and writes stay under the test temp root (`test/maps/artwork_compatibility_test.dart:104-108,130-137,179-188`). |

TIER: LIGHT

## Context

- Compatibility consumes `raw` and the first candidate; the helper also rebuilds a second candidate and builds a mutation template (`test/maps/artwork_compatibility_test.dart:40-45,155-160`, `test/support/map_preparation_fixtures.dart:48-65`). The unfiltered materializer writes each calibrated raster family, 256 files per family (`test/support/map_preparation_fixtures.dart:570-584`); Icebreaker alone has 16 (`tool/maps/calibration.dart:109-126`). The existing mutation template already uses Helipad as a smaller historical Icebreaker inventory (`test/support/map_preparation_fixtures.dart:84-118`).
- Check and both refresh paths take their build context from the verified generation; renewal validates the source index and non-metadata preservation (`tool/maps/pack.dart:2751-2754,2768-2785,2842-2853`). Keep both that behavior and its assertions. ADR-0033, ADR-0034 and ADR-0063 constrain production behavior but are not changed.
- Staged-candidate publication likewise consumes only the first candidate and raw inputs (`test/maps/artwork_publication_test.dart:53-62,81-87,137-138`). It runs shared setup before three qualification cases (`test/maps/artwork_publication_test.dart:475-480,584-586,705-706,737-741`). The full preparation suite intentionally proves determinism with two full candidates (`test/maps/map_preparation_qualification_test.dart:436-443`). The downloaded workflow suite builds a full pinned fixture once and uses real rebuilds in its tests (`test/maps/downloaded_pack_workflows_test.dart:39-45,66-80,398-399,460-469`). All share the two-minute fallback unless they declare a longer guard (`dart_test.yaml:3-7`).

## Decisions

### D1: Build only the fixture each test needs

- **Choice:** Let the synthetic source writer take the fixture calibration. For compatibility, build one baseline from the existing frozen notice and source-lock sentinels and a historical calibration retaining only Icebreaker's Helipad, without the pending marker-floor override. Keep the whole supported map inventory, complete retained grids, real vector compiler, and replacement marker on Woods. Keep every compatibility and drift check; explicitly compare the renewed calibration bytes with the frozen baseline. For staged publication, build one full reviewed baseline and its raw inputs; don't build a second or reduced candidate. Leave complete-inventory and determinism fixtures full where tests consume them.
- **Rejected:** Derive the reduced baseline from an already built full pack, or fake the artwork builder. The first would still pay full fixture setup; the second would stop proving real reproduction and promotion.
- **Reversal cost:** low
- **Important:** no; test data and setup only.
- **Chosen by:** agent

### D2: Apply the existing rebuild guard only to equivalent qualification work

- **Choice:** Use the existing ten-minute guard for compatibility, staged-publication, and equivalent full fixture/rebuild tests that still inherit the two-minute qualification limit. Keep the tag and unrelated budgets unchanged; assert only outcomes, never timings.
- **Rejected:** Raise the timeout for every qualification test or retry slow rows. Both mask unrelated test cost or failures.
- **Reversal cost:** low
- **Important:** no; test runner only.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Release fix scope | #206 only, preserve checks | Timeout-only or unrelated changes | Low | No | User |
| D1 | Fixture work | One reduced compatibility baseline, one full publication baseline | Reduce after a full build or fake artwork | Low | No | Agent |
| D2 | Hang guards | Existing ten-minute guard on matching heavy cases | Global timeout increase or retries | Low | No | Agent |

## Assumptions

None.

## Carried constraints

None.
