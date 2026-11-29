# Review

## Metadata

- **Round:** 1
- **Prior round:** none (targeted recheck of the round 1 required changes)
- **Reviewer:** fresh-context subagent (omp)
- **Reviewed:** Recorded round 1 review and the revised sections of `design.md` and `specs/map-controls/spec.md` that address its four required changes. Static recheck only; no code checks run.

## Findings

### Critical (blocking)

None.

### Moderate

The round 1 findings M1–M4 are fixed and accepted; see Rebuttals.

### Suggestions

Not revisited in this targeted recheck.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. In D2, Flow and Failure, distinguish the guarded inventory continuation from the synchronous selected-map bind against the installed pack. Specify that an entry under a different prepared policy contributes only its retained Auto intent, never its selection or resolved evidence; reinitialization still resets selection and evidence. Cite `lib/application/map_controller.dart:169-173` for the stale-success fence. Preserve the existing selection and load-error behavior; do not add a queue or generation.
2. In D3, describe `select` as having no external production caller and explicitly absorb its existing additive/exclusive behavior into the retained toggle transition. In D1, name `floorRailPreview` in the caller cutover: use the same domain transitions there while keeping its controls, focus and visuals unchanged.
3. Change C2's sole destination to a doc comment on `lib/application/map_controller.dart` `_bindSelectedMap` for the before-first-demand invariant; keep the `map-controls` requirement for the observable bind-time selection and make its Auto-on condition explicit. Add one carried entry for visit/reinitialize lifetimes (destination: the `MapController` class doc comment) and one for visibility-only invalidation on same-policy floor updates (destination: the controller method that applies those updates). Qualify the Scene and projections row accordingly. Preserve the existing behavior that a valid manual choice turns Auto off even if visibility does not change.
4. In Risks / Trade-offs, specify offline tests with a held pack load and a viewport: send two positions for different floors, then observe that the **first** artwork demand uses the latest floor with no base-only demand. For the map switch case, use a destination where the old coordinates would select a non-base floor, and assert no old evidence or floor leaks. Cover a final unresolved or cleared sample and retained Auto-off intent so replay cannot choose an earlier or disallowed floor. Keep state permutations at the pure domain layer; no live-game or user task is needed for these assertions.

CHANGES_APPLIED: yes

## Rebuttals

- **M1 — fixed; accepted by reviewer.** D2, Flow and Failure separate synchronous selection against the installed pack from the inventory continuation, cite the success fence at `lib/application/map_controller.dart:169-173`, and retain only Auto intent across policy identities. Initialization still resets selection and evidence; existing errors and fences remain, without a new queue or generation.
- **M2 — fixed; accepted by reviewer.** D3 identifies the public `select` surface and preserves the additive and exclusive toggle branches. D1 names `floorRailPreview` and requires the domain transitions without changing its controls, focus or visuals.
- **M3 — fixed; accepted by reviewer.** C2 points only to `_bindSelectedMap`; C4 and C5 each have one destination for lifetime and invalidation, respectively. The Scene and projections row limits visibility-only invalidation to same-policy floor updates, D1 retains Auto-off on valid no-op manual choices, and the delta explicitly conditions bind-time selection on Auto being on.
- **M4 — fixed; accepted by reviewer.** Risks / Trade-offs now calls for a completer and viewport, two distinct samples, an assertion on the first artwork demand with no base-only request, a destination that could match the superseded sample, unresolved or cleared evidence and retained Auto-off coverage, and pure-domain tests for other transitions.
