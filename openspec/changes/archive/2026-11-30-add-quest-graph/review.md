# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 (Claude) found no Critical issues and 4 Moderate ones (M1–M4), plus suggestions S1–S4. It gave APPROVE_WITH_CHANGES with six numbered Required Changes still outstanding.
- **Reviewer:** cross-model CLI (claude)
- **Reviewed:** `openspec/changes/add-quest-graph/{review.md,design.md,specs/task-catalog/spec.md,specs/quest-planning/spec.md}` (`proposal.md` is unchanged and was not re-reviewed); `openspec/schemas/specwright/schema.yaml` (`id: review`) and `templates/review.md`; `packages/blackgrid_progress/lib/src/progress_catalog_tasks.dart:1-203`, `packages/blackgrid_progress/lib/src/progress_catalog.dart:185-283`, `packages/blackgrid_progress/test/fixtures/tarkov_dev/regular_tasks.json:1-5`, `packages/blackgrid_progress/pubspec.yaml`, root `pubspec.yaml` (searched for `workspace` and `crypto`).

### Recheck of Required Changes

| # | Round 1 finding | Edit found | Result |
|---|---|---|---|
| 1 | M1 | `design.md` State & Ownership, Reward facts row. It names the parser and stored decoder as constructors, and names the shared-objective rebuild (`CatalogTask._withObjectives`, `progress_catalog_tasks.dart:36-56`, reached from `progress_catalog.dart:198-207`) that "must copy both reward lists". | **Holds.** The wording is reordered but nothing required is missing. The code confirms it: `_withObjectives` copies each field by hand (36-56), and the factory reaches it through `_withSharedObjectives` (`progress_catalog.dart:202` → `progress_catalog_tasks.dart:176`). |
| 2 | M1 | `task-catalog/spec.md`. The "Item grants survive a round trip" WHEN now includes "a rewarding task that shares an objective ID with another task". The "Start and finish items from the existing dataset" WHEN now ends with "and shares an objective ID with another task". | **Holds.** The wording differs slightly but means the same. Both scenarios now go through the rebuild path. |
| 3 | M2 | D3 Choice and the Mechanism Ledger row "New request, worker or refresh retry" both cite `regular_tasks.json:2-4`. | **Holds.** Lines 2-4 show `startRewards`/`finishRewards.items` as `{"item","count","attributes"}` rows, with a separate `offerUnlock` list. Line 4 has a finish grant of `5c0e530286f7747fa1419862` ×2 and a stock unlock of the same item, which is exactly the distinction D3 relies on. |
| 4 | M2 | `## Assumptions` now has **A1** for the 250–280 KB estimate. It says no decision depends on the estimate and that the manifest's recorded counts and digests supersede it. Resource Bounds refers to "size estimate A1". | **Holds.** |
| 5 | M3 | `## Carried constraints` now has C8, C9 and C10, each with one destination that matches the required text. | **Holds.** C10 drops the trailing clause "; no transitive unlock counts", but "immediate dependents only" still rules out transitive counts. The destination requirement also says "This lookup SHALL exclude indirect dependents", so nothing is lost. |
| 6 | M4 | `task-catalog/spec.md` → "Stored catalogs retain item rewards compatibly" now has "Scenario: Malformed stored reward field", worded exactly as required. | **Holds.** It agrees with `ProgressCatalog.fromJson` ("rejecting malformed fields", `progress_catalog.dart:233`) and the Failure table row for stored decode. |

### Recheck of optional S1–S4 clarifications

| # | Edit found | Changes an owner decision? |
|---|---|---|
| S1 | New quest-planning scenario "Target requirements are unknown". | No. It only exercises the existing "including the target" wording in the unlock-path requirement and in D1. |
| S2 | New scenario "Quest has no assigned trader": the quest is local to the unassigned view. This matches Flow & State Gaps ("Use `null` as the view key"). | No. It adds to D1's trader views without touching the cross-trader edge rule or the rejected alternative. D1 still says `Chosen by: user` and its summary row is unchanged. |
| S3 | Flow & State Gaps now says the package tests use the workspace's `crypto` as a dev dependency, and that the raw-body SHA-256 is provenance only. | No. The code supports it: the package uses `resolution: workspace` (`packages/blackgrid_progress/pubspec.yaml:4`) and the root depends on `crypto: ^3.0.8` (`pubspec.yaml:19`). S2 (fixture scope) and D4 are unchanged. |
| S4 | No edit. D3 still says "Omit unknown reward lists". | No. This was optional and leaving it alone is consistent: `_optionalList` decodes an omitted list and an explicit `null` the same way, so the new M4 scenario does not conflict with omission. |

D1–D4 and S1–S4 in the Decisions section and summary table are unchanged in choice, rejected alternative and `Chosen by`.

## Findings

### Critical (blocking)

None.

### Moderate

None. M1–M4 from round 1 are resolved by Required Changes 1–6 (see Recheck).

### Suggestions

- **R2-S1. Cite the direct call site of the rebuild.** `progress_catalog.dart:198-207` reaches `_withObjectives` only indirectly, through `task._withSharedObjectives(shared)` (202). The direct call is `progress_catalog_tasks.dart:176`. Adding `:176` would let an implementer find the copy site straight away. This does not affect any decision.
- **R2-S2. Close S4 in `## Rebuttals`.** The design still omits unknown reward lists, while the existing `toJson` writes explicit `null` (`progress_catalog_tasks.dart:197-200`). Both decode the same, so this is harmless. A one-line author note in Rebuttals would record that the difference is deliberate.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

These are the round 1 Required Changes, rechecked in this round. All of them have been applied and hold (see Metadata → Recheck of Required Changes).

1. `design.md` → State & Ownership, "Reward facts" Owner cell names the shared-objective rebuild and requires it to copy both reward lists. **Applied.**
2. `specs/task-catalog/spec.md` → both reward scenarios include a task whose objective ID is shared with another task. **Applied.**
3. `design.md` → D3 Choice and the Mechanism Ledger row cite `regular_tasks.json:2-4`. **Applied.**
4. `design.md` → `## Assumptions` records the fixture size estimate as A1. **Applied.**
5. `design.md` → `## Carried constraints` adds C8, C9 and C10, each with a single destination. **Applied.**
6. `specs/task-catalog/spec.md` → adds "Scenario: Malformed stored reward field". **Applied.**

CHANGES_APPLIED: yes

## Rebuttals

<!-- Author: fixed (cite) or rebutted (reason) per finding. A Critical/Moderate rebuttal counts only once marked "accepted by reviewer". -->