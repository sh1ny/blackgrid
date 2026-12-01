# task-availability Specification

## Purpose

Works out, for each task in a game mode, whether the player has done it, can take it now or is locked out, and why, from the mode's task catalog and the player's local progress, in plain Dart that any app can share.

## Requirements

### Requirement: Every catalog task gets one result

Given one mode's task catalog, that mode and a snapshot of the player's progress in it, the rules SHALL return exactly one result per catalog task, in catalog order. Each result SHALL hold a status (`done`, `available` or `locked`), the checked reasons and the unchecked reasons. Progress for task IDs that are not in the catalog SHALL be ignored.

#### Scenario: Results follow the catalog

- **WHEN** the rules run over a catalog of 3 tasks with empty progress
- **THEN** they return 3 results in the catalog's task order, each with a status

#### Scenario: Progress for an unknown task

- **WHEN** the progress snapshot records task `gone-1` as finished and `gone-1` is not in the catalog
- **THEN** the results are the same as without that record, and no error is raised

### Requirement: Results are deterministic and side-effect free

The rules SHALL depend only on their inputs: the same catalog, mode, progress and edition table SHALL give equal results on every run and platform. They SHALL NOT read the clock, files, network, settings or any other state.

#### Scenario: Repeated evaluation

- **WHEN** the rules run twice over the same frozen fixture and progress
- **THEN** both runs return equal results, reason for reason

#### Scenario: Progress changes between runs

- **WHEN** the rules run, the player level in the snapshot is raised from 4 to 10 and the rules run again
- **THEN** the second run reflects level 10 and the first run's results are unchanged

### Requirement: Recorded task state decides done and started

A task recorded as finished SHALL be `done`. A task recorded as failed SHALL be `done` unless the catalog says it is restartable, in which case it SHALL be evaluated as not started. A task recorded as started SHALL be `available` and marked started, without evaluating its gates. A task with no recorded state, or an explicit unset, SHALL count as not started.

#### Scenario: Finished task

- **WHEN** task A is recorded finished and its level gate would fail
- **THEN** A is `done` with the reason finished and no gate reasons

#### Scenario: Failed restartable task

- **WHEN** task A is recorded failed, the catalog marks A restartable, and all its gates pass
- **THEN** A is `available` and not marked started

#### Scenario: Failed with unknown restartability

- **WHEN** task A is recorded failed and its restartable flag is unknown
- **THEN** A is `done` with the reason failed

### Requirement: A failing checked gate locks the task

A not-started task SHALL be `locked` when at least one checked gate fails or a known trader-level or dialogue gate still needs confirmation, and `available` otherwise. A locked result SHALL list every failing checked gate, not only the first. The unchecked reasons SHALL be listed whether the task is locked or available.

#### Scenario: Two gates fail

- **WHEN** a not-started task needs level 15 and Prapor loyalty 2, and the player is level 10 with Prapor at loyalty 1
- **THEN** the task is `locked` with a level reason (needs 15, has 10) and a loyalty reason (Prapor needs at least 2, has 1)

#### Scenario: Failing gate beside an unchecked one

- **WHEN** a not-started task fails its level gate and also has a global-variable requirement
- **THEN** the task is `locked` with the level reason and lists the global-variable requirement as unchecked

### Requirement: Player level gate

A task whose minimum player level is above the player's recorded level SHALL fail its level gate. A minimum of 1 or less SHALL always pass. When the minimum is above 1 and the player's level is unset, or the task's minimum is unknown, the level gate SHALL be unchecked.

#### Scenario: Level too low

- **WHEN** a not-started task has minimum level 20 and the player is level 19
- **THEN** the task is `locked` with a level reason naming 20 and 19

#### Scenario: Level not entered

- **WHEN** a not-started task has minimum level 20 and the player's level is unset
- **THEN** the level gate is listed as unchecked and does not lock the task

### Requirement: Trader loyalty gate

A level requirement SHALL use recorded loyalty and its comparison. With no recorded loyalty, a known requirement SHALL lock with an unchecked reason naming the trader, comparison and level, unless a lower-bound check passes at the trader's lowest catalog level (zero if levels are unknown). Unknown comparison, value or requirement type, or a reputation requirement, SHALL be unchecked and SHALL NOT lock on its own.

#### Scenario: Loyalty met

- **WHEN** a task requires Skier level at least 3 and the player has Skier at 3
- **THEN** the loyalty gate passes

#### Scenario: Reputation requirement

- **WHEN** a task requires Fence reputation at most -1
- **THEN** that requirement is listed as unchecked and does not lock the task

#### Scenario: Loyalty not entered

- **WHEN** a not-started task needs Mechanic loyalty at least 2 and that loyalty is unset
- **THEN** it is locked and lists the requirement as unchecked, naming Mechanic, the comparison and level 2

#### Scenario: Upper bound with loyalty not entered

- **WHEN** a not-started task needs Ragman loyalty at most 2 and that loyalty is unset
- **THEN** it is locked and lists the requirement as unchecked; the rules do not assume the player has loyalty 1

#### Scenario: A real zero prevents a level-one shortcut

- **GIVEN** Fence's catalog lists levels 0 to 2 and a not-started task requires at least Fence level 1
- **WHEN** the rule checks that gate with the recorded loyalty unset, 0, and 1, in turn
- **THEN** the first locks with an unchecked reason, the second locks with a failed check naming 0, and the third passes

#### Scenario: A known level-one floor still passes

- **GIVEN** a trader's lowest listed level is 1 and recorded loyalty is unset
- **WHEN** a task requires at least level 1 or greater than level 0
- **THEN** the loyalty gate passes without claiming a recorded level

#### Scenario: No catalog levels to establish a positive floor

- **WHEN** recorded loyalty is unset and the trader or its levels are missing from the catalog
- **THEN** at least level 0 passes, but at least level 1 or greater than level 0 locks with an unchecked reason

### Requirement: Unknown trader requirements remain unchecked

An unknown trader-requirements list SHALL produce a list-level unchecked reason for a not-started task; a known empty list SHALL pass without that reason.

#### Scenario: Unknown trader requirements remain uncertain

- **WHEN** a not-started task's trader requirements are unknown, while its other gates are known and pass
- **THEN** the task is available with a list-level unchecked trader-requirements reason, distinct from a known empty list which has no such reason

### Requirement: Prerequisite gate

A prerequisite SHALL pass when the prerequisite task's recorded state is one of its accepted statuses: finished for complete, started for active, failed for failed. Otherwise it SHALL fail and name the statuses it needs, so must-be-failed and must-be-active prerequisites read differently from completion. Unknown accepted statuses SHALL be ignored, and a prerequisite with none known SHALL be unchecked, as SHALL an unknown prerequisite list.

#### Scenario: Prerequisite not done

- **WHEN** task B requires task A complete and A has no recorded state
- **THEN** B is `locked` with a prerequisite reason naming A and complete

#### Scenario: Must-be-failed prerequisite

- **WHEN** task B requires task A failed and A is recorded finished
- **THEN** B is `locked` with a prerequisite reason naming A and failed

#### Scenario: Unknown prerequisite list

- **WHEN** task B's prerequisites are unknown in the catalog
- **THEN** B lists its prerequisites as unchecked and they do not lock it

### Requirement: Finished active-only prerequisite is unchecked

When a prerequisite accepts active but not complete, and the prerequisite task is recorded finished, the prerequisite SHALL be unchecked rather than failed, because the task may have unlocked while the prerequisite was active.

#### Scenario: Prerequisite finished after unlocking

- **WHEN** task B requires task A active only and A is recorded finished
- **THEN** B lists the prerequisite on A as unchecked and is not locked by it

#### Scenario: Prerequisite never taken

- **WHEN** task B requires task A active only and A has no recorded state
- **THEN** B is `locked` with a prerequisite reason naming A and active

### Requirement: Alternative tasks close a task

A not-started task SHALL fail if an alternative is in a listed status, or if both list each other as completion conflicts and the alternative is started. An active prerequisite between them prevents the inferred lock; an unknown prerequisite status leaves it unchecked. Reasons SHALL name the alternative and distinguish exact from inferred locks. A missing alternatives list or uninterpretable status row for a recorded alternative SHALL be unchecked.

#### Scenario: Alternative completed

- **WHEN** task A has alternative B accepting complete and B is recorded finished
- **THEN** A is `locked` with an alternative reason naming B

#### Scenario: Alternative not taken

- **WHEN** only task A lists B as a completion conflict and B is recorded started
- **THEN** A's alternative gate passes

#### Scenario: A recorded alternative has unknown conflict statuses

- **WHEN** task A's alternative B is recorded started, but the row's accepted statuses are unknown
- **THEN** task A carries an unchecked alternative reason naming B and is not locked by that row

#### Scenario: An active prerequisite is not an inferred acceptance conflict

- **WHEN** a task requires its reciprocal completion alternative to be active and that alternative is recorded started
- **THEN** the prerequisite passes and the inferred acceptance rule does not lock the task
- **AND** an explicit completion conflict still locks a not-started peer when its source status matches

#### Scenario: Reciprocity is not transitive

- **WHEN** A and B list each other as completion conflicts, B and C list each other, A and C have no conflict rows, and C is recorded started
- **THEN** B is locked naming C, and A's alternative gate passes

#### Scenario: Unknown prerequisite status cannot prove an inferred lock

- **WHEN** A and B list each other as completion conflicts, A's prerequisite row on B has unknown statuses, and B is recorded started
- **THEN** A is not locked by B and lists an unchecked alternative reason naming B

### Requirement: Faction gate

A BEAR-only or USEC-only task SHALL fail its faction gate when the player's recorded faction is the other one. An unset player faction for a faction-restricted task, or an unknown task faction, SHALL make the gate unchecked. A task open to any faction SHALL pass.

#### Scenario: Wrong faction

- **WHEN** a not-started task is USEC-only and the player is BEAR
- **THEN** the task is `locked` with a faction reason naming USEC

#### Scenario: Faction not entered

- **WHEN** a not-started task is BEAR-only and the player's faction is unset
- **THEN** the faction gate is listed as unchecked

### Requirement: Game mode gate

The evaluated mode SHALL be one of regular, PvE or seasonal. A task whose game-mode restriction list is known and does not include the evaluated mode's tarkov.dev name SHALL fail its game-mode gate. An unknown or absent restriction list SHALL pass, because the catalog is already scoped to the mode.

#### Scenario: Regular-only task in PvE

- **WHEN** a task restricted to `regular` is evaluated for PvE
- **THEN** the task is `locked` with a game-mode reason

#### Scenario: No restriction

- **WHEN** a task has no game-mode restriction
- **THEN** the game-mode gate passes in every mode

### Requirement: Edition gate from a reviewed table

The rules SHALL take edition restrictions from a versioned table that maps task IDs to the editions allowed or excluded. Each entry SHALL name its source. A task with an entry SHALL fail its edition gate when the player's recorded edition is a known table edition that the entry does not permit. An unset or unrecognised player edition SHALL make the gate unchecked. A task without an entry SHALL pass.

#### Scenario: Edition excluded

- **WHEN** a task's entry allows only edition `unheard` and the player's edition is `standard`
- **THEN** the task is `locked` with an edition reason

#### Scenario: Unrecognised edition

- **WHEN** a task has an edition entry and the player's recorded edition is `collector-2031`, which the table does not know
- **THEN** the edition gate is listed as unchecked

### Requirement: Undecidable gates are listed, never locking

Global-variable requirements, other requirements of unknown type, unknown other-requirement lists, nonzero or unknown delays, and required prestige SHALL be listed as unchecked and SHALL NOT lock when no known gate blocks. The separate trader-dialogue and loyalty requirements define the unchecked locks. Started and done tasks SHALL list no unchecked requirements.

#### Scenario: Global-variable gate

- **WHEN** a not-started task's checked gates all pass and it has a global-variable requirement
- **THEN** the task is `available` and lists that requirement as unchecked

#### Scenario: Catalog stored before other requirements were kept

- **WHEN** a not-started task's other requirements are unknown because its catalog was stored before they were kept
- **THEN** the task lists other requirements as unchecked and is not locked by them

### Requirement: Rules are proved on frozen tarkov.dev data

The rules SHALL be tested against a committed, unchanged excerpt of real regular and PvE tarkov.dev task data with source URLs and fetch date. Each data-backed gate SHALL have a real excerpt case. Unknown, malformed, absent-field and input-boundary cases SHALL be proved with small synthetic catalog/progress tests, without fabricating source facts.

#### Scenario: Excerpt covers each gate

- **WHEN** the offline test suite runs
- **THEN** each data-backed gate (level, loyalty, prerequisite including failed and active, alternative, faction, game mode, edition, global variable, dialogue, delay, prestige and reputation) is exercised by at least one task from the excerpt; catalog uncertainty and input-boundary cases are exercised by synthetic tests

#### Scenario: Excerpt edited out of shape

- **WHEN** the excerpt's recorded source or fetch date is removed
- **THEN** the offline test suite fails

### Requirement: Rules run without Flutter or Windows

The rules and the edition table SHALL be usable from a plain Dart program with no Flutter or Windows dependency, in the same package as the task catalog model.

#### Scenario: Plain Dart run

- **WHEN** the rules' tests run under plain `dart test`
- **THEN** they pass without loading Flutter or any Windows library

#### Scenario: Flutter dependency introduced

- **WHEN** a change adds a Flutter or Windows-only dependency to the package
- **THEN** the offline dependency check fails

### Requirement: Unconfirmed trader dialogue locks a not-started quest

A catalog dialogue requirement SHALL lock a not-started quest and be listed as unchecked with its source trader IDs when known. A quest's recorded started or terminal state SHALL take precedence, including a state entered by hand through the existing progress store. The rules SHALL NOT infer a conversation from a trader's level or a different quest's state.

#### Scenario: Dialogue without progress evidence
- **WHEN** a not-started quest requires dialogue with a trader and its other gates pass
- **THEN** it remains locked with an unchecked dialogue reason naming the trader

#### Scenario: Manually recorded accepted quest
- **WHEN** the current progress snapshot records the dialogue-gated quest as started after the player accepts it and records that state by hand
- **THEN** the quest is available and marked started without an unchecked dialogue reason
- **AND** clearing the recorded state makes the dialogue lock show again

#### Scenario: A failed restartable dialogue quest
- **WHEN** a dialogue-gated quest is recorded failed and is restartable
- **THEN** the quest is evaluated as not started and the unchecked dialogue lock applies

### Requirement: Season 1 quest gates do not depend on level or prerequisite presence

A real level of zero and a known empty prerequisite list SHALL pass only those respective gates. The rules SHALL still evaluate a quest's trader requirements, dialogue and alternatives, with the same mode-scoped facts used by other gates. The number of low-level or prerequisite-free quests SHALL NOT affect evaluation or invalidate a catalog.

#### Scenario: Level-zero loyalty quest
- **WHEN** a quest of minimum level zero and no prerequisites requires trader loyalty 2
- **THEN** loyalty 1 keeps it locked with the trader and required level named, and loyalty 2 removes that lock

#### Scenario: Level-zero quest with known empty gates
- **WHEN** the level-zero quest instead has known empty trader, dialogue and alternative lists, and its other gates pass
- **THEN** it is available without unchecked reasons from those fields

#### Scenario: Picking one quest closes its direct group peers
- **WHEN** a level-zero quest is recorded started, each peer lists it as a completion conflict and is listed by it as one, and neither quest in each pair has an active or unknown prerequisite on the other
- **THEN** those peers are locked with an inferred alternative reason naming the started quest, while unrelated quests keep their own availability
