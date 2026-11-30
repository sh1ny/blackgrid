# Quest graph rules

## Why

M11's quest tree needs to answer which quests lead to a goal and which quests grant an item. This change supplies the rules and tests the complete prerequisite graph, unlock paths, item lookup and Kappa and Lightkeeper flag counts against frozen tarkov.dev data.

## What Changes

- Build a prerequisite graph per catalog mode, with a view for each trader. Keep cross-trader requirements and the statuses each prerequisite accepts.
- List the quest chain leading to a target and the quests that depend on a given quest.
- Keep item rewards granted at quest start and finish in the catalog, including quantities. Look up the quests that grant a given item ID. Trader stock unlocks and non-item rewards are out of scope.
- Count catalog flags for Kappa and Lightkeeper. An unknown flag is unchecked, not false.
- Freeze the graph and reward facts for every quest in regular, PvE and seasonal mode. Leave the existing availability fixtures unchanged.
- Leave the tree, state changes, suggestions, finished quest counts, loyalty goals and all UI to other changes. The owner checks the in-game result at M11 close, when those views exist.

## Capabilities

### New Capabilities

- `quest-planning`: Per-trader prerequisite views, unlock paths, dependent quest and item reward lookup, and catalog flag counts.

### Modified Capabilities

- `task-catalog`: Retain and restore item rewards from the existing task dataset.

## Impact

Rules, catalog parsing and the compatible task JSON extension live in `packages/blackgrid_progress`. No new endpoint, persisted graph, progress writer, or Flutter dependency. Specwright design and pre-ship reviews use the Claude CLI; the reviewer order is `claude`, `omp`, with Codex excluded.

## Decision Making

DECISION_MAKING: important
Source: setting

| # | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|
| S1 | Index start and finish item grants, preserving phase and count. | Completion items only. | Medium: later search results would change. | Yes: binds the catalog and search. | user |
| S2 | Add a compact freeze of every quest in all three modes. | Use only the existing availability excerpts. | Low: a new capture and test update. | Yes: changes what the offline proof covers. | user |
| S3 | Count required, not required and unchecked flags; leave finished counts to change 5. | Count finished quests in this change. | Medium: overlaps the later goals interface. | Yes: binds M11 scope. | user |
| S4 | Run the required reviews with Claude CLI; set `cross_model: true` and `order: [claude, omp]`. | Use the configured subagent route or include Codex. | Low: reviewer settings are reversible. | Yes: changes the project's review route. | user |

### Branch gate

The pinned `sw` 0.39.1 reported interface 3. The normal gate cannot start on an existing feature branch. The dispatch authorized the manual check for this Orca worktree: `feat/add-quest-graph` was clean, `HEAD`, `main` and the freshly fetched `origin/main` all pointed to `15c4d5ab`, and no change or archive of this name existed. The checkout did not need a new binary or a branch switch.

## Release Notes

Blackgrid now has the rules for tracing quest prerequisites and finding quests by item reward. This change does not add a quest planning screen.

### Added

- Rules for tracing the quests that lead to a target, finding the quests it directly unlocks, and looking up items granted at quest start or finish.
