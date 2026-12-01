# Proposal

## Why

Quests → Progress shows `0 of 0` for Lightkeeper even though the catalog has no Lightkeeper unlock chain. Every Lightkeeper flag in the committed regular, PvE and Seasonal catalogs is false, so all three will show unavailable requirements under the new rule. The Kappa count is correct, but it does not say which requirements it leaves out. Fix both before closing M11 (quest planning).

## What Changes

- Say how many listed Kappa quests are finished. Explain that trader loyalty, player level and Collector’s item hand-ins are separate and do not count toward that number.
- If no quest is flagged for Lightkeeper in the current mode, say that its requirements are unavailable. The quest inspector and suggestion rules report Lightkeeper membership as unknown in the same case.
- Add an “I have Lightkeeper access” checkbox. It records only what the player enters in the current mode and wipe, identifies it as unverified, and supports Undo.
- Leave Kappa counting and trader loyalty unchanged. Lightkeeper stays out of loyalty. Do not add missing quests, guess IDs or import earlier finishes.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `quest-planning`: Distinguish missing Lightkeeper coverage from negative membership; keep raw flag counts.
- `quest-tree`: Clarify Kappa’s count, show missing Lightkeeper requirements and expose the manual access control.
- `manual-progress`: Set and undo the access value only in the displayed mode and wipe.
- `local-progress`: Store the access value as an independent manual player register.

## Impact

The quest catalog, suggestion rules, inspector and Progress pane share the same coverage rule. The checkbox adds a register tag to the local event ledger. The SQLite schema, application version and existing events stay unchanged. Older builds cannot read a wipe once it contains an access event; current builds continue to read existing histories.

## Decision Making

DECISION_MAKING: important
- **Source:** `openspec/specwright.yaml`.

### S1: Clarify Kappa without recounting

- **Choice:** Keep the listed-quest count and name the requirements it excludes.
- **Rejected:** Treat the quest fraction as overall Kappa progress or change which quests count.
- **Reversal cost:** Low.
- **Important:** Yes; defines what the player can conclude from the count.
- **Chosen by:** User, 2026-12-01.

### S2: Treat missing Lightkeeper data as unknown

- **Choice:** With no affirmative flag in a mode, show unavailable requirements and unknown quest membership.
- **Rejected:** Treat all-false data as proof that no quests are required, or fill the gap with guessed quests or IDs.
- **Reversal cost:** Low.
- **Important:** Yes; changes what the player is told about the unlock chain.
- **Chosen by:** User, 2026-12-01.

### S3: Let players record access, not inferred quest progress

- **Choice:** Add an undoable checkbox for this mode and wipe. Label it as player-entered and unverified. Keep Lightkeeper out of loyalty and do not change quest state.
- **Rejected:** Infer access or finishes, share access across wipes, or add a loyalty rank.
- **Reversal cost:** Medium; the entry persists, and older builds cannot read a wipe that contains it.
- **Important:** Yes; defines the new manual value and its limits.
- **Chosen by:** User, 2026-12-01.

## Release Notes

Quests → Progress now explains what the Kappa quest count includes. You can also record whether you have Lightkeeper access for the current mode and wipe.

### Fixed

- Kappa counts finished quests from its listed requirements. Trader loyalty, player level and Collector's item hand-ins are separate.
- When Lightkeeper's quest requirements are missing, Progress says they're unavailable and the quest inspector shows Lightkeeper membership as unknown.

### Added

- Check "I have Lightkeeper access" to record your own access. You can undo it, and it doesn't change any quest states.
