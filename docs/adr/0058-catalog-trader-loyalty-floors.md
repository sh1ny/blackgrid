# 0058 - Trader loyalty floors come from the mode catalog

- Status: accepted
- Date: 2026-12-01 (change `add-progress-goals`)
- Source: reviewed design D1 and owner decision S4
- Extends: ADR-0042 and ADR-0055; no accepted ADR is superseded.

## Context and problem

The trader parser kept only positive level numbers. That made Fence's entire level list unavailable when the catalog listed 0, 1 and 2, even though the local progress ledger already supports zero. The quest evaluator also assumed that an unset trader level could not be below one. Meanwhile, Quests needs the next level's catalog requirements without assuming anything about the player's standing.

## Decision

- Retain distinct nonnegative catalog loyalty levels, including zero. The existing manual loyalty register and picker still accept only a listed level for a trader with more than one level. A recorded zero is not unset.
- When the recorded rank is unset, a lower-bound quest gate passes only if the trader's lowest catalog level meets it. If levels are unknown, use zero as the conservative lower bound. Keep other known unchecked loyalty comparisons locked, and check a recorded level exactly as before. Standing is not a recorded fact in these rules.
- Keep the existing rank-number list in the version-one catalog snapshot. Store optional player level, standing and commerce requirements by listed rank. Missing wire values are unknown, and a real commerce zero is known to have no requirement. An older snapshot without the optional facts keeps its rank numbers; the next successful refresh supplies any listed requirements. The existing damaged-progress-block behavior still applies.

## Consequences

Quests can show the next rank's requirements from the same refresh and read the same recorded loyalty as Settings. Season 1 removed sales volume as a requirement, so the Progress view does not show commerce; it keeps standing unchecked until the app has a source for the player's standing. No progress register, downloader or separate cache is added.
