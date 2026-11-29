# Proposal

## Why

Floor selection, Auto and the resolved player floor are updated separately. M11 starts with the floor-state change agreed in the November 28 architecture review: put those rules together and apply a position that arrives before its map is ready.

## What Changes

- Keep one pure domain floor state per map. The controller owns its lifetime; the workspace and rail read it.
- When a map binds, Auto uses the latest position received for it while it was loading. A position does not change selection if Auto is off or its height is unresolved.
- Give marker ownership one public rule: an explicit owner wins; otherwise classify by position. Remove unused floor-policy and selection entry points or make them serve production callers.
- Keep floor keys, focus, visuals, pack data and all other floor behavior unchanged. Do not touch alerts or screenshot cleanup.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `map-controls`: Auto applies an early position when the selected map binds.

## Impact

Map domain rules, `MapController`, workspace and rail state inputs, and offline floor tests. No dependencies, stored data or assets change. This corrective entry does not advance a quest-planning exit criterion.

## Decision Making

DECISION_MAKING: important
Source: setting

- S1 — Floor state and early positions. Choice: one domain state per map, with early Auto replay as the only behavior change. Rejected: leave the controller's split state and patch just the load path, which would leave floor rules spread across transitions. Reversal cost: low. Important: yes (visible behavior when loading). Chosen by: user.
- S2 — Marker ownership. Choice: one explicit-first rule for marker consumers. Rejected: leave ownership precedence to each consumer, which would let them disagree. Reversal cost: low. Important: yes (shared contract). Chosen by: user.
- S3 — Floor keys and focus. Choice: leave ownership and behavior where they are. Rejected: move keyboard and focus logic into this change, which would widen the review. Reversal cost: low. Important: yes (scope affecting a later change). Chosen by: user.

## Release Notes

Auto now uses a player position received while the map is still loading.

### Fixed

- Auto selects the player's floor as soon as the map is ready, without waiting for another position.
