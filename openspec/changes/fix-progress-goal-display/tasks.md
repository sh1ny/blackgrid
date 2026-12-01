# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| quest-planning → Lightkeeper membership needs affirmative catalog data | Lightkeeper requirements are available | `packages/targrid_progress/test/quest_suggestions_test.dart` | reports cross-trader direct unlocks with statuses and independent flags | green |
| quest-planning → Lightkeeper membership needs affirmative catalog data | Seasonal unlock root missing | `packages/targrid_progress/test/progress_goals_test.dart` | frozen Lightkeeper flags are unavailable without changing raw goal counts | green |
| quest-planning → Lightkeeper membership needs affirmative catalog data | Frozen catalogs lack affirmative data | `packages/targrid_progress/test/progress_goals_test.dart` | frozen Lightkeeper flags are unavailable without changing raw goal counts | green |
| quest-planning → Lightkeeper membership needs affirmative catalog data | A correction supplies the only affirmative flag | `test/ui/quests/quest_progress_test.dart` | Progress counts corrected flags and a handed-off finish once | green |
| quest-planning → Suggestions explain each unfinished quest | Reasons for a quest with direct unlocks | `packages/targrid_progress/test/quest_suggestions_test.dart` | reports cross-trader direct unlocks with statuses and independent flags | green |
| quest-planning → Suggestions explain each unfinished quest | Missing flags and terminal tasks | `packages/targrid_progress/test/quest_suggestions_test.dart` | keeps locked and started quests in order, omits terminal tasks | green |
| quest-tree → Inspector shows the selected quest | Full details | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Full details | green |
| quest-tree → Inspector shows the selected quest | Unknown flags and rewards | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Unknown flags and rewards | green |
| quest-tree → Inspector shows the selected quest | Lightkeeper requirements are unavailable | `test/ui/quests/quest_progress_test.dart` | Seasonal goals explain missing requirements and count only Kappa finishes | green |
| quest-tree → Inspector shows the selected quest | Reward item missing from item data | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Reward item missing from item data | green |
| quest-tree → Inspector shows the selected quest | Prerequisite needing a status other than finished | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Prerequisite needing a status other than finished | green |
| quest-tree → Quests has a Progress view | Switch views and return | `test/ui/quests/quest_progress_test.dart` | Progress shows goals and loyalty and preserves the Tree selection and scroll | green |
| quest-tree → Quests has a Progress view | Missing catalog | `test/ui/quests/quest_progress_test.dart` | Progress does not show facts from an earlier mode or wipe | green |
| quest-tree → Quests has a Progress view | Unreadable progress with catalog data | `test/ui/quests/quest_progress_test.dart` | read failure leaves catalog counts and names the failure (false) | green |
| quest-tree → Quests has a Progress view | The graph cannot be drawn | `test/ui/quests/quest_progress_test.dart` | invalid Tree does not hide Progress | green |
| quest-tree → Quests has a Progress view | Graph error and unreadable progress | `test/ui/quests/quest_progress_test.dart` | read failure leaves catalog counts and names the failure (true) | green |
| quest-tree → Goal text distinguishes listed quests from unavailable requirements | Kappa counts recorded finishes only | `test/ui/quests/quest_progress_test.dart` | Seasonal goals explain missing requirements and count only Kappa finishes | green |
| quest-tree → Goal text distinguishes listed quests from unavailable requirements | Lightkeeper root missing | `test/ui/quests/quest_progress_test.dart` | Seasonal goals explain missing requirements and count only Kappa finishes | green |
| quest-tree → The player can record Lightkeeper access in Progress | Set and undo access | `test/ui/quests/quest_progress_test.dart` | Lightkeeper access can be checked, unchecked and undone without changing quests | green |
| quest-tree → The player can record Lightkeeper access in Progress | Unchecking is a manual value | `test/ui/quests/quest_progress_test.dart` | Lightkeeper access can be checked, unchecked and undone without changing quests | green |
| quest-tree → The player can record Lightkeeper access in Progress | No readable current wipe | `test/ui/quests/quest_progress_test.dart` | read failure leaves catalog counts and names the failure (false); Progress does not show facts from an earlier mode or wipe | green |
| quest-tree → The player can record Lightkeeper access in Progress | Saved but not yet reread | `test/ui/quests/quest_progress_test.dart` | Lightkeeper access waits for committed readback before another action | green |
| quest-tree → The player can record Lightkeeper access in Progress | Access write fails | `test/ui/quests/quest_progress_test.dart` | Lightkeeper access reports write and undo failures without changing value | green |
| manual-progress → Lightkeeper access is entered independently in the shown wipe | Persists and can be undone after reopening | `test/application/lightkeeper_access_test.dart` | access survives reopening in its own mode and wipe and undo leaves quests alone | green |
| manual-progress → Lightkeeper access is entered independently in the shown wipe | Other mode and new wipe have independent values | `test/application/lightkeeper_access_test.dart` | access survives reopening in its own mode and wipe and undo leaves quests alone | green |
| manual-progress → Lightkeeper access is entered independently in the shown wipe | An old control is invoked | `test/application/lightkeeper_access_test.dart` | stale access edits and undo cannot cross the displayed scope | green |
| manual-progress → Any value can be cleared to unknown | Clear level | `test/application/manual_progress_controller_test.dart` | clear records unset and reads unknown | green |
| manual-progress → Any value can be cleared to unknown | Clear unknown value | `test/application/manual_progress_controller_test.dart` | clear is disabled for an unknown value | green |
| manual-progress → Any value can be cleared to unknown | Access has no separate clear action | `test/ui/quests/quest_progress_test.dart` | Lightkeeper access can be checked, unchecked and undone without changing quests | green |
| local-progress → Progress values are independent typed registers | Independent objective fields | `test/domain/local_progress_test.dart` | absolute objective counts do not replace completion | green |
| local-progress → Progress values are independent typed registers | Lightkeeper access round trip | `test/application/lightkeeper_access_test.dart` | access survives reopening in its own mode and wipe and undo leaves quests alone | green |
| local-progress → Progress values are independent typed registers | Invalid access event | `test/data/local_progress_store_test.dart` | rejects non-manual or non-Boolean Lightkeeper access without appending | green |
| local-progress → Progress values are independent typed registers | Unset and invalid counts | `test/domain/local_progress_test.dart` | unset wins without resurrection and negative counts reject | green |

## 1. Fix goal display and access

- [x] 1.1 Write ADR-0059 (C4) and index it in `openspec/architecture.md`. Validate its link and the approved constraint destinations C1–C3 in the change deltas with strict OpenSpec validation.
- [x] 1.2 Add the frozen-catalog, Seasonal widget, scoped access and typed event regressions from the test map. Run the new frozen and Seasonal widget cases before implementation and verify that they fail on the false Lightkeeper claims. Use fixed expected counts, not counts computed using the source flags under test. Synchronize queue/readback fixtures with explicit barriers.
- [x] 1.3 Derive coverage once on the effective catalog and use it in suggestions, the inspector and Progress. Show the Kappa wording and exclusions without changing either tally or loyalty. Run the portable goal and suggestion files plus the Progress and inspector widget files. Confirm the corrected catalog and unavailable cases in the map.
- [x] 1.4 Add the manual-only typed access register, scoped write and readback hold, and checkbox with guarded Undo/Redo (C2–C4). Run the scoped access, ledger and manual progress test files plus the Progress widget and real-font layout files. Mark the passing scenarios green.
- [x] 1.5 Run the pinned analysis, fast offline tests (on CI if gaming), release-note check and strict OpenSpec validation. Keep the game and owner profile untouched.

## Workflow follow-up

- Use frozen inputs to prove coverage; do not make a live feed part of the test. The strict-decoder limit on older builds is an accepted downgrade consequence, not a check that launches an old app against owner data. Live-game comparison remains the owner's M11 check.
- Stop for the owner's build OK. Run pre-ship review, ship, answer Codex and KintsugiReview, and watch checks. Archive on the PR branch after code CI is green and both reviewers are addressed. The owner merges.
