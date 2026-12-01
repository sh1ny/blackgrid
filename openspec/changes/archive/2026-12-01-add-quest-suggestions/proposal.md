# Proposal

## Why

M11 needs next-quest reasons before M14 can show them: direct unlocks, Kappa and Lightkeeper membership, and whether the known availability gates permit finishing a quest now. Its two fixture criteria cover those reasons and the Season 1 locks that level-zero quests can carry even without prerequisite quests.

## What Changes

- Return suggestion reasons from the mode catalog and local progress, without a UI or a new source of progress.
- Keep a known loyalty requirement locked until it is met, keep unconfirmed trader conversations locked and unchecked, and name the chosen quest when it closes another choice.
- Keep missing data distinct from level zero, empty requirements, and a goal flag set to false. Accept the feed without judging it by how many quests have low levels or empty prerequisites.
- Out of scope: the suggestion list, goal totals and loyalty guidance, catalog corrections, and changes to other progress consumers. The owner checks suggestions in play in M14, when the list exposes them.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `quest-planning`: Adds next-quest suggestions with unlock, goal and finish-now reasons.
- `task-availability`: Adds conservative treatment for known trader-level and dialogue locks, and accounts for pick-one choices when a sibling is taken.

## Impact

Rules and offline fixtures in `packages/targrid_progress`. No new dependencies, persistence, fetch, or app UI.

## Decision Making

DECISION_MAKING: important

Source: setting; the owner delegated in-scope important decisions for this change in the 2026-12-01 dispatch.

### S1: Ship rules without a list view

- **Choice:** Prove the two M11 exit criteria with portable rules and fixtures.
- **Rejected:** Ship the M14 list early; it is a separate milestone change.
- **Reversal cost:** medium.
- **Important:** yes — binds the milestone boundary.
- **Chosen by:** user.

### S2: Treat Season 1 gates as real restrictions

- **Choice:** Honor catalog loyalty, dialogue and pick-one locks without a feed-shape guard.
- **Rejected:** Treat empty prerequisites and level zero as startable on their own, or reject a feed in which they are common.
- **Reversal cost:** medium.
- **Important:** yes — changes which quests can be suggested as ready.
- **Chosen by:** user.

## Release Notes

Targrid now works out why a quest is worth doing next and what still locks it. The suggestion list is not part of this release.

### Added

- Quest planning rules report which quests a task unlocks, whether it counts toward Kappa or Lightkeeper, and whether its availability is confirmed.

### Fixed

- Quest availability accounts for trader loyalty, unconfirmed trader conversations, and mutually exclusive quest choices, even when a quest has no player-level or prerequisite gate.
