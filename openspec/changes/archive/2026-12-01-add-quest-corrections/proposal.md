# Proposal

## Why

M11 change 7 covers quests that tarkov.dev is missing or has not yet updated. It advances the correction fixture criterion: replace a corrected quest, add a missing quest once, and report when tarkov.dev catches up without applying the correction again. [Upstream issue #886](https://github.com/the-hideout/tarkov-data-manager/issues/886) is context only, not a source for correction entries.

## What Changes

- Load a hand-kept, mode-scoped file alongside both cached and fresh quest catalogs. Known quests keep their tarkov.dev ID; missing quests get a stable Targrid key. Every active entry records the observed game version and date.
- Match a missing quest to a unique tarkov.dev quest by English title and trader, with a known faction able to distinguish variants. Report ambiguous matches for the owner to resolve with an explicit ID. Use the official quest once it matches; when the owner removes the old entry, retain the identity mapping so users who skip releases keep their progress.
- Read task-state events under both IDs as one history in the matching mode and wipe. Keep the existing winner order and Undo/Redo; new edits after handoff use the official ID. Do not guess objective identity transfers.
- Show caught-up and unusable corrections in catalog diagnostics. Do not change item prices, keep/sell requirements, raid timers, or the upstream cache and refresh rules.
- Ship an empty correction file, an explicitly synthetic example, and instructions for the owner to add entries after merge. Only the owner enters real facts, by hand from the game's task screen. No agents, screenshots, memory, traffic, server reads, or unapproved third-party quest data. Unknown prerequisites and unlocks need not be filled in.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `task-catalog`: apply a local quest view over a validated upstream snapshot and report corrections that need attention.
- `manual-progress`: keep task-state history visible and editable across the change to a confirmed official ID.
- `local-progress`: admit Targrid provisional quest IDs and support guarded undo across two identities representing one task state.

## Impact

Quest catalog assembly, catalog diagnostics, the shared manual-progress path and scoped ledger undo. No extra network requests, ledger schema migration, version bump, or change to the roadmap. The existing M11 live-game check remains the owner's milestone check; real data entry is not a build or archive gate.

## Decision Making

DECISION_MAKING: important

Source: setting (`openspec/specwright.yaml`)

### S1. Correction data and authoring

- Choice: Bundle an empty hand-kept file and provide synthetic fixtures and instructions; the owner enters real observations after merge.
- Rejected: Pre-populate production data or collect observations from screenshots or other software.
- Reversal cost: medium.
- Important: yes — defines the data provenance and scope boundary.
- Chosen by: user.

### S2. Quest surface only

- Choice: Feed correction data and remapped state to quest views and rules, not to the keep/sell item list.
- Rejected: Extend the overlay into item requirements and advice.
- Reversal cost: medium.
- Important: yes — changes which decisions a correction can affect.
- Chosen by: user (item 221: “Quests only for now”).

### S3. Carry the history

- Choice: Keep the whole task-state history available after handoff, including Undo and Redo.
- Rejected: Copy only the winning value and start a new canonical undo history.
- Reversal cost: high.
- Important: yes — the choice affects durable user data.
- Chosen by: user (item 221: “Carry full history, undo works”).

## Release Notes

Targrid can load hand-entered quest corrections and keep your quest states when tarkov.dev catches up. This release does not include any quest corrections yet.

### Added

- Quest corrections can fill gaps in the quest catalog. When an official quest replaces one, its recorded states and undo history stay available.
