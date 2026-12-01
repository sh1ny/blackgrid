# Quest planning delta

## ADDED Requirements

### Requirement: Suggestions explain each unfinished quest

For one mode's planning catalog and progress, the rules SHALL return one suggestion per task not classified as done, in catalog order. Each suggestion SHALL include its availability and reasons, direct prerequisite edges to dependents, and independent Kappa and Lightkeeper membership (required, not required, or unchecked). Unlock reasons SHALL retain accepted statuses and SHALL NOT claim the dependent is ready or that completion satisfies a different status.

#### Scenario: Reasons for a quest with direct unlocks
- **WHEN** B from another trader accepts A complete, C accepts A failed, and A counts toward Kappa but not Lightkeeper
- **THEN** A's suggestion contains direct edges to B and C with their accepted statuses, required Kappa and not-required Lightkeeper
- **AND** a quest that requires only B and not A does not appear among A's unlocks

#### Scenario: Missing flags and terminal tasks
- **WHEN** a locked task's Kappa flag is unknown and its Lightkeeper flag is true, and other tasks are finished or permanently failed
- **THEN** the locked task is included with its lock reasons, unchecked Kappa and required Lightkeeper
- **AND** the finished and permanently failed tasks are omitted

### Requirement: Finish-now suggestions do not infer missing progress

The finish-now reason SHALL describe gate readiness: whether a started quest can remain in play or an unstarted quest can be taken with all gates confirmed. It SHALL NOT certify objectives, inventory or turn-in. Finishable requires available status and no unchecked availability reasons. A checked blocker means blocked; if uncertainty alone prevents confirmation, the reason is unchecked. Goal flags are separate from readiness.

#### Scenario: Confirmed availability
- **WHEN** a quest is recorded started or all of its applicable availability gates pass with none unchecked
- **THEN** its suggestion is finishable under the availability rules

#### Scenario: Unknown requirement input
- **WHEN** a quest has an unset player level for a nontrivial minimum, an unknown requirement list, or an unconfirmed trader dialogue
- **THEN** its suggestion is unchecked, not finishable, and carries the corresponding unchecked availability reason

#### Scenario: A checked blocker does not hide unknown inputs
- **WHEN** a quest has a checked blocker and an unchecked gate
- **THEN** its suggestion is blocked and carries both the checked reason and the unchecked reason
