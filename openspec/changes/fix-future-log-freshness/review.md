# Review

## Metadata

- **Round:** 2
- **Prior round:** APPROVE_WITH_CHANGES; four required corrections.
- **Reviewer:** fresh-context subagent (omp)
- **Reviewed:** Rechecked only the four required changes against the revised design and both spec deltas, the cited reducer source, and ADR-0048 D8. No tests or live checks ran.

## Findings

### Critical (blocking)

None.

### Moderate

None open. M1–M4 are resolved as recorded below.

### Suggestions

None.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

None outstanding.

CHANGES_APPLIED: yes

## Rebuttals

- **M1 — Fixed; accepted by reviewer.** Design C2 and the cleanup requirement distinguish the actual restart end's opt-in and clock bounds from the publishing queue's freshness window. The cleanup delta rejects a future actual end even with a fresh queue, and the design's failure text applies the freshness window only to the timestamp used for freshness.
- **M2 — Fixed; accepted by reviewer.** The audio delta defines the inclusive interval exhaustively. The design maps both exact endpoints and both one-microsecond exclusions to fixed-clock unit tests, the future match-found case to no playback, and all three future cleanup cases to controller tests. It checks that a later fresh queue does not revive a rejected ending and retains the positive stale-actual-end case and its file-window assertion.
- **M3 — Fixed; accepted by reviewer.** Design Context cites `lib/domain/raid_lifecycle.dart:867-885,915-925,965-980,996` and distinguishes the previously observed profile selection from the publishing queue without assuming their timestamps are ordered.
- **M4 — Fixed; accepted by reviewer.** C3 and C4 both cite ADR-0048 D8 as binding and each names one implementation-facing destination: the shared helper's doc comment for ownership and the cleanup spec for discarding the held ending. The cleanup delta asserts that neither the rejected future queue nor a later fresh queue starts cleanup for that raid. These destinations preserve both decisions without changing the accepted ADR.
