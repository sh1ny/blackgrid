# Proposal

## Why

M11's Quests area shows individual quests, but not how many are finished toward Kappa or Lightkeeper or what the next trader loyalty level needs. This change proves the goal counts and unchecked flags, loyalty requirements and unchecked standing, and the Progress layout with the real fonts; the owner checks the numbers in game at milestone close, when they can compare with their own progress.

## What Changes

- Add a read-only Progress view alongside Tree in Quests. Reuse the Quests area's controls and text styles so M14 can restyle the view without changing what it counts.
- Show recorded finished quests out of known-required quests for Kappa and Lightkeeper separately, with an unchecked count for each goal. A finished quest with an unknown flag does not count as required or finished toward that goal.
- Show the current hand-entered trader loyalty level and the next level's player-level and standing thresholds. Do not guess the current level or its target. Standing is always unchecked; there is no standing entry. Season 1 removed sales volume as a requirement, so the view never shows money spent.
- Retain the trader requirements from the existing catalog download. Commerce zero means no requirement; missing commerce stays unknown. Older snapshots keep their loyalty level numbers and load with unknown thresholds. The portable quest gate keeps reading the same hand-entered loyalty.
- Keep a real loyalty level 0 when the catalog lists it, so Fence's actual levels can use the existing Settings picker. The portable quest gate no longer passes a loyalty-1 requirement on unset progress for a trader whose catalog permits level 0.
- Update the M11 roadmap scope and exit criterion and give M15 screenshot scanning the trader standing read. Do not add screenshot reading, a new editor, a quest suggestions list, or an app-frame redesign here.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `quest-planning`: Adds progress toward each goal from the mode's catalog and recorded finished quests, and derives the next loyalty level from recorded loyalty and catalog levels.
- `quest-tree`: Adds the Progress view to Quests without replacing the tree.
- `task-catalog`: Retains per-level player level, standing and commerce requirements, and admits catalog loyalty level 0.
- `manual-progress`: The existing loyalty picker offers level 0 only for traders whose catalog lists it.
- `task-availability`: Bases the unset-loyalty lower-bound exception on the catalog instead of assuming every trader starts at 1.

## Impact

Plain-Dart progress rules and catalog decoding, Quests presentation, and offline fixtures. No new dependency, request, progress register, log input or version bump.

## Decision Making

DECISION_MAKING: important

- **Source:** Repository setting, confirmed by the dispatch. The owner approved S1–S3 on 2026-12-01 and explicitly added S4 after the frozen trader data revealed Fence's zero rank. Build approval is separate.

### S1: Count recorded finishes toward each known goal

- **Choice:** Show finished out of required, plus the unchecked flag count, independently for each goal.
- **Rejected:** Show only catalog totals; that omits the player's progress.
- **Reversal cost:** Low.
- **Important:** yes — changes what counts toward a goal and what the player sees.
- **Chosen by:** user.

### S2: Show known loyalty requirements without guessing

- **Choice:** Use the existing hand-entered level, with no guessed target when it is unknown and no target at the highest catalog level. Show standing as unchecked until screenshot scanning can read it. Keep commerce zero distinct from unknown in the catalog, but never show spending.
- **Rejected:** Assume loyalty 1 when no entry exists, or add a standing or spending editor; the former can name the wrong target, and the latter is out of scope.
- **Reversal cost:** Medium.
- **Important:** yes — changes the requirements the player sees and fixes which inputs can verify them.
- **Chosen by:** user.

### S3: Add Progress without a new visual design

- **Choice:** Reuse the existing Quests segmented control, panel, scroll and inspector text patterns. Keep the tree and shell unchanged.
- **Rejected:** Wait for a new design or introduce charts, colors or a different layout ahead of M14.
- **Reversal cost:** Low.
- **Important:** yes — adds a user-visible view and sets what M14 restyles.
- **Chosen by:** user.

### S4: Keep a real zero loyalty rank

- **Choice:** Admit catalog level 0 through the same manual register and account for it in the quest gate. Continue to treat an unset level as unknown.
- **Rejected:** Drop Fence's whole level list or skip the zero row; either drops a real choice, and the latter can still say a level-1 quest gate passes without proof.
- **Reversal cost:** Medium.
- **Important:** yes — affects a Settings choice and the portable quest gate.
- **Chosen by:** user, 2026-12-01: “Fix it in this change.”

## Release Notes

Quests now shows how many recorded quests you've finished toward Kappa and Lightkeeper, and what you need for the next trader loyalty level.

### Added

- In Quests, choose Progress to see finished and required quests for Kappa and Lightkeeper. Quests with unknown goal flags are counted separately.
- See your recorded trader loyalty and the next level's player-level and standing requirements. Targrid shows standing as unchecked because it cannot read it yet.

### Fixed

- Fence's level 0 can be set in Settings when the catalog lists it.
