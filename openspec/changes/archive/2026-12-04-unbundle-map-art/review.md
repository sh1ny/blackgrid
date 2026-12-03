All three round 2 required changes are now handled; I checked the design, the delta specs and the tracked files they name. Here is the review:

# Review

## Metadata

- **Round:** 3
- **Prior round:** 2 (APPROVE_WITH_CHANGES: M-1, M-2, M-3, S-1, S-2)
- **Reviewer:** Claude (Opus 5.5), read-only design-gate recheck
- **Reviewed files:**
  - `openspec/changes/unbundle-map-art/{proposal.md,design.md,review.md}` (round 2 review read before this round)
  - `openspec/changes/unbundle-map-art/specs/{prepared-map-packs,runtime-map-artwork,runtime-map-data,release-bundle-integrity,settings-page}/spec.md`
  - `openspec/roadmap.md:17-38`, `AGENTS.md`
  - `tool/maps/pack.dart:2598-2611`, which still prints "Run: mise run maps:rebuild" for every non-reproduction. The design records this as a destination to change.
  - `README.md:9`, `PRODUCT.md:66`, `docs/qualification/m0/provenance.json` (the `docs/vision/mapscreen.png` entries)
  - Tracked PNG inventory under `docs/screenshots/`, `docs/vision/`, `docs/qualification/m3/` and `.impeccable/review/current/`

### Disposition of round 2 required changes

| Item | Disposition |
|---|---|
| M-1 encoder drift routing | **Resolved.** |
| M-2 Actions cache key | **Resolved.** |
| M-3 tracked map-art inventory | **Resolved.** |
| S-1 scope of the PNG pin sentence | **Applied.** |
| S-2 bundle control reference | **Applied.** |

**M-1:**
- `design.md:196` ("Encoder failure routing") makes the `checkActive` failure path tell apart:
  - a mismatch from re-encoding an admitted PNG, which names the affected source pins and points to the reviewed encoder migration, not `mise run maps:rebuild`;
  - preparation changes that a rebuild can fix.
- It names `packReproducedLine` and the diagnostic at `pack.dart:2605-2610` as destinations.
- The `AGENTS.md` destination routes this failure, including after a Flutter or SDK change, to: stop, do not rebuild, open a reviewed migration.
- `specs/prepared-map-packs/spec.md:37-39` now says the check names the affected pin, directs the operator to a reviewed encoder migration rather than `maps:rebuild`, and leaves pins unchanged.
- The vector/compiler scenario (`:99-101`) still correctly names `maps:rebuild`, which matches the design's split.

**M-2:**
- `design.md:190` keeps a schema-versioned exact key and adds a restore prefix for the same cache schema, so a marker-only update no longer cold-fetches the artwork.
- Every restored entry that is used is rehashed and pruned to the active plan, and "no fallback key grants authority".
- Only the default branch saves the cache; PR and tag jobs restore only.
- The Failure table (`:172`) records that a rerun after a cold run that failed before saving must fetch every required pin again.

**M-3:** `design.md:198` adds a "Repository artwork inventory" gap. It names every map screenshot I found:
- `docs/screenshots/map.png`
- `docs/vision/mapscreen.png` (beyond what round 2 listed)
- all five `docs/qualification/m3/*.png`
- the nine `.impeccable/review/current/` map captures (`01`–`08`, `17`)

I matched each name to the tracked files. The gap also:
- updates the references in `README.md:9`, `PRODUCT.md:66` and the screenshot provenance records;
- keeps art-free captures;
- reviews the rest of the image/vector inventory outside `assets/maps/` against the categories round 2 named, with a check that no known art-rendering file remains;
- records the deleted paths as input to the owner-led purge plan (`roadmap.md:38`) without writing or running that plan.

**S-1:** `spec.md:185` now limits the reviewed-original rule to "new original and pixel pins".

**S-2:** `design.md:193` compares bundle controls byte for byte with the repository's verified active generation, not with the bundle's own pointer.

## Findings

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

- **S-1.** `docs/qualification/m0/provenance.json` records `docs/vision/mapscreen.png` by path and hash, and `docs/plans/2026-10-06-0242-…-plan.md:39` cites it as a style reference. The design's "screenshot provenance records" wording covers the first. When writing tasks, name both files: update the provenance record to say the file was removed, and leave the historical plan text alone, as `:198` already allows.
- **S-2.** Tasks should turn the inventory review at `design.md:198` into a reviewed, checked-in list or a one-off task step with its result in evidence. That way the "no known art-rendering file remains" outcome can be checked, not just asserted.

## Verdict

APPROVE_WITH_CHANGES. All three round 2 required changes are resolved within the owner-approved scope (S1, D1, C3), and both suggestions were applied. No new blocking or moderate issue was found. The two suggestions above are for the task-writing stage.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

None remain. M-1, M-2 and M-3 from round 2 are satisfied by `design.md:172,190,196,198` and `specs/prepared-map-packs/spec.md:37-39,185`.

## Rebuttals

None. No rebuttals were recorded against round 2. Owner-approved decisions (staged re-derivation, encoder-only migration from unchanged pixels, separate approval for incompatible formats) were not reopened.

CHANGES_APPLIED: yes