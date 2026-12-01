# Task availability delta

## MODIFIED Requirements

### Requirement: A failing checked gate locks the task

A not-started task SHALL be `locked` when at least one checked gate fails or a known trader-level or dialogue gate still needs confirmation, and `available` otherwise. A locked result SHALL list every failing checked gate, not only the first. The unchecked reasons SHALL be listed whether the task is locked or available.

#### Scenario: Two gates fail

- **WHEN** a not-started task needs level 15 and Prapor loyalty 2, and the player is level 10 with Prapor at loyalty 1
- **THEN** the task is `locked` with a level reason (needs 15, has 10) and a loyalty reason (Prapor needs at least 2, has 1)

#### Scenario: Failing gate beside an unchecked one

- **WHEN** a not-started task fails its level gate and also has a global-variable requirement
- **THEN** the task is `locked` with the level reason and lists the global-variable requirement as unchecked

### Requirement: Trader loyalty gate

A trader requirement of type level SHALL be checked against recorded loyalty using its comparison and value. With no recorded loyalty, a known nontrivial requirement SHALL lock with an unchecked reason naming the trader, comparison and level. The at-least floor of 1 or less and a greater-than floor below 1 SHALL still pass. An unknown comparison, value or requirement type, or a reputation requirement, SHALL be unchecked and SHALL NOT lock on its own.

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

### Requirement: Undecidable gates are listed, never locking

Global-variable requirements, other requirements of unknown type, unknown other-requirement lists, nonzero or unknown delays, and required prestige SHALL be listed as unchecked and SHALL NOT lock when no known gate blocks. The separate trader-dialogue and loyalty requirements define the unchecked locks. Started and done tasks SHALL list no unchecked requirements.

#### Scenario: Global-variable gate

- **WHEN** a not-started task's checked gates all pass and it has a global-variable requirement
- **THEN** the task is `available` and lists that requirement as unchecked

#### Scenario: Catalog stored before other requirements were kept

- **WHEN** a not-started task's other requirements are unknown because its catalog was stored before they were kept
- **THEN** the task lists other requirements as unchecked and is not locked by them

## ADDED Requirements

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
