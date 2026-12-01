# Task availability delta

## MODIFIED Requirements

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
