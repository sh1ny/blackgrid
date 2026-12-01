# Tasks

## Test map

Paths in this table are relative to `packages/targrid_progress/test/`.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| Suggestions explain each unfinished quest | Reasons for a quest with direct unlocks | `quest_suggestions_test.dart` | reports cross-trader direct unlocks with statuses and independent flags | green |
| Suggestions explain each unfinished quest | Missing flags and terminal tasks | `quest_suggestions_test.dart` | keeps locked and started quests in order, omits terminal tasks | green |
| Finish-now suggestions do not infer missing progress | Confirmed availability | `quest_suggestions_test.dart` | reports known gate readiness for both startable and started quests | green |
| Finish-now suggestions do not infer missing progress | Unknown requirement input | `quest_suggestions_test.dart` | does not call unchecked gates finishable | green |
| Finish-now suggestions do not infer missing progress | A checked blocker does not hide unknown inputs | `quest_suggestions_test.dart` | retains both checked and unchecked reasons when blocked | green |
| A failing checked gate locks the task | Two gates fail | `task_rules_test.dart` | locked result lists every failing gate | green |
| A failing checked gate locks the task | Failing gate beside an unchecked one | `task_rules_test.dart` | failing gate locks and unchecked gates are still listed | green |
| Trader loyalty gate | Loyalty met | `task_rules_gates_test.dart` | loyalty at the required level passes | green |
| Trader loyalty gate | Reputation requirement | `task_rules_gates_test.dart` | reputation requirement is always unchecked | green |
| Trader loyalty gate | Loyalty not entered | `task_rules_gates_test.dart` | unset loyalty locks for at least 2 and names the requirement | green |
| Trader loyalty gate | Upper bound with loyalty not entered | `task_rules_gates_test.dart` | unset loyalty locks for at most 2 and names the requirement | green |
| Alternative tasks close a task | Alternative completed | `task_rules_gates_test.dart` | completed alternative locks | green |
| Alternative tasks close a task | Alternative not taken | `task_rules_gates_test.dart` | started alternative accepting complete passes | green |
| Alternative tasks close a task | A recorded alternative has unknown conflict statuses | `task_rules_gates_test.dart` | recorded alternatives with unknown conflict statuses stay unchecked | green |
| Alternative tasks close a task | An active prerequisite is not an inferred acceptance conflict | `task_rules_fixture_test.dart` | frozen quest groups honor active prerequisites and distinguish choice locks | green |
| Alternative tasks close a task | Reciprocity is not transitive | `season_task_rules_test.dart` | reciprocal choices do not close quests through a third quest | green |
| Alternative tasks close a task | Unknown prerequisite status cannot prove an inferred lock | `season_task_rules_test.dart` | unknown prerequisite statuses prevent a reciprocal acceptance lock | green |
| Undecidable gates are listed, never locking | Global-variable gate | `task_rules_gates_test.dart` | global-variable gate is unchecked and available | green |
| Undecidable gates are listed, never locking | Catalog stored before other requirements were kept | `task_rules_gates_test.dart` | unknown other requirements and delay are unchecked | green |
| Unconfirmed trader dialogue locks a not-started quest | Dialogue without progress evidence | `task_rules_fixture_test.dart` | frozen dialogue gate locks until the quest is recorded started | green |
| Unconfirmed trader dialogue locks a not-started quest | Manually recorded accepted quest | `task_rules_fixture_test.dart` | frozen dialogue gate locks until the quest is recorded started | green |
| Unconfirmed trader dialogue locks a not-started quest | A failed restartable dialogue quest | `season_task_rules_test.dart` | restartable failure restores the dialogue lock | green |
| Season 1 quest gates do not depend on level or prerequisite presence | Level-zero loyalty quest | `season_task_rules_test.dart` | zero level does not bypass trader loyalty | green |
| Season 1 quest gates do not depend on level or prerequisite presence | Level-zero quest with known empty gates | `season_task_rules_test.dart` | zero and empty requirements are distinct from missing facts | green |
| Season 1 quest gates do not depend on level or prerequisite presence | Picking one quest closes its direct group peers | `season_task_rules_test.dart` | accepting one level-zero choice closes its direct peers | green |

## 1. Record the availability decision

- [x] 1.1 Verify A2: `git show 7ce952bb:openspec/roadmap.md` confirms the two M11 exit criteria and the M14 list placement.
- [x] 1.2 Write ADR 0055 and update the architectural summary and ADR index for 0043, 0053 and 0055 (C1, C4, C5). Verify that the new ADR preserves recorded-state precedence and distinguishes the two kinds of choice lock.

## 2. Honor Season 1 quest gates

- [x] 2.1 Write regression fixtures and update M9 assertions for loyalty, dialogue and direct reciprocal choices. Confirm the new gate assertions fail against the old evaluator.
- [x] 2.2 Implement checked and unchecked season locks while preserving valid zero, empty and missing catalog facts (C3, C6). Run the affected task rule tests and turn their test-map rows green.

## 3. Explain quest suggestions

- [x] 3.1 Write suggestion fixtures covering direct unlocks, both goal flags, unfinished quest order and gate readiness. Confirm they fail against the old package interface.
- [x] 3.2 Implement immutable suggestions on the existing graph using the shared availability and unlock lookup, without reading objective or inventory completion (C2). Run the suggestion and graph tests and turn the suggestion rows green.
- [x] 3.3 Verify the combined change with `mise run analyze`, `mise run test`, `openspec validate add-quest-suggestions --strict`, and `mise run release-notes -- --check openspec/changes/add-quest-suggestions/proposal.md`.

## Workflow follow-up

- Archive and sync both delta specs on the PR branch after CI and reviewers clear the code head. Watch the archive head without merging it.
- The owner checks suggestions in play in M14. No live-game verification is part of this change.
