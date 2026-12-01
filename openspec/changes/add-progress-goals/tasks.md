# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| task-catalog → Traders and their loyalty levels are retained | Traders with levels | `packages/targrid_progress/test/parse_traders_test.dart` | keeps source trader levels in ascending order, including zero | green |
| task-catalog → Traders and their loyalty levels are retained | Malformed levels | `packages/targrid_progress/test/parse_traders_test.dart` | missing or invalid level numbers become unknown | green |
| task-catalog → Traders and their loyalty levels are retained | Duplicate level numbers | `packages/targrid_progress/test/parse_traders_test.dart` | duplicate level numbers become unknown | green |
| task-catalog → Trader levels retain their catalog requirements | Known level requirements | `packages/targrid_progress/test/parse_traders_test.dart` | keeps frozen player level, standing and zero commerce for each rank | green |
| task-catalog → Trader levels retain their catalog requirements | Partial requirements | `packages/targrid_progress/test/parse_traders_test.dart` | keeps known facts beside malformed or missing requirements | green |
| task-catalog → Trader levels retain their catalog requirements | Positive commerce in legacy data | `packages/targrid_progress/test/parse_traders_test.dart` | keeps known facts beside malformed or missing requirements | green |
| task-catalog → Stored trader levels retain requirements compatibly | Round trip | `packages/targrid_progress/test/progress_catalog_json_test.dart` | keeps distinct trader requirements through catalog storage | green |
| task-catalog → Stored trader levels retain requirements compatibly | Older level-only catalog | `packages/targrid_progress/test/progress_catalog_json_test.dart` | loads original trader rank lists with unknown requirements | green |
| task-availability → Trader loyalty gate | Loyalty met | `packages/targrid_progress/test/task_rules_gates_test.dart` | loyalty at the required level passes | green |
| task-availability → Trader loyalty gate | Reputation requirement | `packages/targrid_progress/test/task_rules_gates_test.dart` | reputation requirement is always unchecked | green |
| task-availability → Trader loyalty gate | Loyalty not entered | `packages/targrid_progress/test/task_rules_gates_test.dart` | unset loyalty locks for at least 2 and names the requirement | green |
| task-availability → Trader loyalty gate | Upper bound with loyalty not entered | `packages/targrid_progress/test/task_rules_gates_test.dart` | unset loyalty locks for at most 2 and names the requirement | green |
| task-availability → Trader loyalty gate | A real zero prevents a level-one shortcut | `packages/targrid_progress/test/task_rules_gates_test.dart` | distinguishes unset, zero and one for a trader with rank zero | green |
| task-availability → Trader loyalty gate | A known level-one floor still passes | `packages/targrid_progress/test/task_rules_gates_test.dart` | only universally satisfied unset loyalty comparisons pass | green |
| task-availability → Trader loyalty gate | No catalog levels to establish a positive floor | `packages/targrid_progress/test/task_rules_gates_test.dart` | unknown catalog levels do not establish a positive floor | green |
| manual-progress → Trader loyalty uses the trader's real levels | Fence bounded | `test/ui/settings/settings_your_progress_test.dart` | Fence selects a catalog level zero and can clear it | green |
| manual-progress → Trader loyalty uses the trader's real levels | Trader without level zero | `test/application/manual_progress_controller_test.dart` | loyalty choices follow the trader's catalog levels | green |
| manual-progress → Trader loyalty uses the trader's real levels | Single-level trader | `test/application/manual_progress_controller_test.dart` | single-level traders are not listed | green |
| manual-progress → Trader loyalty uses the trader's real levels | No task catalog | `test/application/manual_progress_controller_test.dart` | without a task catalog only player values are editable | green |
| quest-planning → Only recorded finishes count toward known quest goals | Finished quests on frozen data | `packages/targrid_progress/test/progress_goals_test.dart` | counts recorded finishes and source membership in each frozen mode | green |
| quest-planning → Only recorded finishes count toward known quest goals | Finishing a quest with an unchecked goal flag | `packages/targrid_progress/test/progress_goals_test.dart` | finished unchecked quests and failed required quests do not count | green |
| quest-planning → Only recorded finishes count toward known quest goals | Progress is unreadable | `packages/targrid_progress/test/progress_goals_test.dart` | absent progress leaves only the finished counts unknown | green |
| quest-planning → Next loyalty comes from the recorded level and catalog | Next catalog level | `packages/targrid_progress/test/progress_goals_test.dart` | only reports the next listed level's requirements | green |
| quest-planning → Next loyalty comes from the recorded level and catalog | Unknown loyalty is not level one | `packages/targrid_progress/test/progress_goals_test.dart` | does not guess an unset or unlisted current rank | green |
| quest-planning → Next loyalty comes from the recorded level and catalog | Highest known loyalty | `packages/targrid_progress/test/progress_goals_test.dart` | highest rank has no next target | green |
| quest-planning → Next loyalty comes from the recorded level and catalog | Zero and absent thresholds | `packages/targrid_progress/test/progress_goals_test.dart` | standing stays unchecked with known zero or an unknown threshold | green |
| quest-tree → Inspector shows the selected quest | Full details | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Full details | green |
| quest-tree → Inspector shows the selected quest | Unknown flags and rewards | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Unknown flags and rewards | green |
| quest-tree → Inspector shows the selected quest | Reward item missing from item data | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Reward item missing from item data | green |
| quest-tree → Inspector shows the selected quest | Prerequisite needing a status other than finished | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Prerequisite needing a status other than finished | green |
| quest-tree → Quests has a read-only Progress view | Switch views and return | `test/ui/quests/quest_progress_test.dart` | Progress shows goals and loyalty and preserves the Tree selection and scroll | green |
| quest-tree → Quests has a read-only Progress view | Missing catalog | `test/ui/quests/quest_progress_test.dart` | Progress does not show facts from an earlier mode or wipe | green |
| quest-tree → Quests has a read-only Progress view | Unreadable progress with catalog data | `test/ui/quests/quest_progress_test.dart` | read failure leaves catalog counts and names the failure (false) | green |
| quest-tree → Quests has a read-only Progress view | The graph cannot be drawn | `test/ui/quests/quest_progress_test.dart` | invalid Tree does not hide Progress | green |
| quest-tree → Quests has a read-only Progress view | Graph error and unreadable progress | `test/ui/quests/quest_progress_test.dart` | read failure leaves catalog counts and names the failure (true) | green |
| quest-tree → Quest navigation from Progress returns to Tree | An inspector quest link returns to Tree | `test/ui/quests/quest_progress_test.dart` | inspector quest link returns to Tree and reveals its quest | green |
| quest-tree → Quest navigation from Progress returns to Tree | Ctrl F returns to Tree | `test/ui/quests/quest_progress_test.dart` | Ctrl F on Progress returns to Tree and focuses search | green |
| quest-tree → Quest navigation from Progress returns to Tree | An ordinary switch keeps Tree hidden | `test/ui/quests/quest_progress_test.dart` | Progress shows goals and loyalty and preserves the Tree selection and scroll | green |
| quest-tree → Loyalty lists requirements without verifying standing | Next level requirements are readable | `test/ui/quests/quest_progress_test.dart` | lists next player level and standing, never spending or a standing input | green |
| quest-tree → Loyalty lists requirements without verifying standing | No standing evidence | `test/ui/quests/quest_progress_test.dart` | standing stays unchecked for zero, unknown, and a set Fence cooldown reputation | green |
| quest-tree → Loyalty lists requirements without verifying standing | No target | `test/ui/quests/quest_progress_test.dart` | unknown current and highest level do not show a target | green |
| quest-tree → Progress fits both Quests widths with the real fonts | Both real-font widths | `test/ui/quests/quest_progress_layout_test.dart` | real-font Progress layout fits at 960 and 1660 px (960.0), real-font Progress layout fits at 960 and 1660 px (1660.0) | green |
| quest-tree → Progress fits both Quests widths with the real fonts | Long names or many traders | `test/ui/quests/quest_progress_layout_test.dart` | real-font Progress layout fits at 960 and 1660 px (960.0), real-font Progress layout fits at 960 and 1660 px (1660.0) | green |

## 1. Catalog requirements and zero-rank loyalty gates

- [x] 1.1 Confirm ADR-0057 is free, write the catalog-bounded loyalty floor and storage contract (C3), and update `openspec/architecture.md`; check the ADR number and index link.
- [x] 1.2 Add red catalog and gate tests, using a small checked-in projection of the frozen trader rows with source provenance and synthetic missing/invalid cases. Add the Settings zero-and-clear test using parsed trader levels; confirm red on scoped tests before the fix.
- [x] 1.3 Retain optional trader thresholds, validate stored rows and keep legacy rank-only caches usable (C4). Admit zero rank through the unchanged Settings register and use the catalog floor for unset quest comparisons. Run `parse_traders_test.dart`, `progress_catalog_json_test.dart`, `task_rules_gates_test.dart`, quest suggestion and season gate callers, and the affected Settings and manual progress tests. Mark the relevant rows green.

## 2. Pure goal and next-loyalty progress

- [x] 2.1 Add red portable tests for exact goal counts across the three frozen modes, a finished unknown-flag quest, unreadable progress, and recorded, unset and highest loyalty with known and unknown thresholds. Confirm red on `progress_goals_test.dart`.
- [x] 2.2 Derive goal progress by sharing catalog flag counting and only counting recorded finishes toward true flags (C1). Derive next loyalty and its thresholds without commerce or inferred standing. Run `progress_goals_test.dart` and the existing goal flag and quest planning tests. Mark the relevant rows green.

## 3. Quests Progress view and real-font proof

- [x] 3.1 Write red widget tests for view switching, both tree navigation routes, no-data and stale/unreadable states, graph failure, and loyalty requirement text. Add real-font viewport and scrolling tests in the existing offline shell harness at 960×720 and 1660×870. Confirm red on the two scoped files.
- [x] 3.2 Implement the read-only pane with existing Quests patterns and current-mode/current-wipe progress only. Keep Tree mounted with hidden focus excluded, route quest-opening actions back to Tree, and show unavailable reasons independently of the graph (C2, C5). Run both new widget files and the affected existing Quests screen, search, inspector and geometry tests. Mark the relevant rows green.
- [x] 3.3 Update `openspec/roadmap.md`: change 5 records the Season 1 scope and existing manual level, the exit criterion says standing is never shown as met, and M15's screenshot-scanning change includes trader standing. Confirm those three locations in the roadmap and validate the changeset and proposal release notes.

## Workflow follow-up

- The owner compares the game's goal and loyalty numbers at M11 close, using their own progress. This is not an agent check or a prerequisite for archiving the PR branch.
- Run pre-ship review, ship, address both GitHub reviewers, and archive on the PR branch. Wait for green CI and resolved review threads on the archived head. The owner merges.
