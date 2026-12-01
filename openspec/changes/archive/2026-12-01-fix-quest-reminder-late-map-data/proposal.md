# Proposal

## Why

When map data arrives after the queue identifies a map, the quest items reminder's waiting note can stay visible until an unrelated source changes ([#123](https://github.com/sh1ny/targrid/issues/123)). This is M11 change 6 and advances no M11 exit criterion.

## What Changes

- Clear the waiting note when the queued map's data arrives and the reminder can be decided. Do not replay an alert that missed its map-known transition.
- Read quest objective IDs from existing marker metadata through `MapController`, and remove the separate parser.
- Add an offline regression test that fails before the fix with the map loading after queue entry.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `audio-alerts`: Clear the quest items waiting note when late map data makes the check possible.

## Impact

Map and Alerts controllers, service composition and offline controller tests. No change to alert timing, settings, saved data or dependencies.

## Decision Making

DECISION_MAKING: important
- **Source:** setting; the owner delegated in-scope important decisions on 2026-12-01 and pre-approved this change's proposal, design and build gates.

### S1: Preserve the map-known audio trigger

- **Choice:** Clear the note on late data but leave playback on the map-known transition.
- **Rejected:** Play as soon as the data arrives; this could speak after the moment the reminder was meant for and would change the existing audio contract.
- **Reversal cost:** Low.
- **Important:** Yes; affects what the player hears.
- **Chosen by:** agent, delegated by owner.

## Release Notes

The quest items reminder no longer keeps showing its waiting note after map data loads.

### Fixed
- Clear the quest items waiting note when map data arrives after the queue starts. (#123)
