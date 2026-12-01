# Manual progress delta

## ADDED Requirements

### Requirement: Lightkeeper access is entered independently in the shown wipe

Checking or unchecking access SHALL record a manual Boolean in the displayed mode’s active wipe using the fenced entry rules. Undo SHALL restore the preceding value, including unset, and Redo SHALL restore the removed value. No access edit or compensation SHALL write a quest, objective, trader or other player value. Access SHALL NOT be inferred from logs, quest states or catalog flags.

#### Scenario: Persists and can be undone after reopening
- **WHEN** the player records Lightkeeper access in Seasonal wipe A and reopens Targrid in that wipe
- **THEN** the manual value is still checked and can be undone to its previous value, with recorded quest states unchanged

#### Scenario: Other mode and new wipe have independent values
- **WHEN** a wipe with checked access is replaced by another local wipe, or the effective mode changes to a mode without an access entry
- **THEN** the newly shown wipe has no access entry and the prior entry remains in its original wipe

#### Scenario: An old control is invoked
- **WHEN** an access edit or Undo for one scope is invoked after a wipe or effective-mode change, or waits in the write queue across that change
- **THEN** no access event is appended to either scope by that stale action

## MODIFIED Requirements

### Requirement: Any value can be cleared to unknown

Each player, trader and station value SHALL offer a clear action that records an unset value; for a task, choosing not started records the unset value. Cleared values SHALL read as unknown, not as zero or an older value. The Lightkeeper access control SHALL be the exception: it SHALL offer no separate Clear action. Undo SHALL restore unset when the change had no earlier value.

#### Scenario: Clear level
- **WHEN** the player's PvE level is 34 and the player clears it
- **THEN** PvE's current level is unknown

#### Scenario: Clear unknown value
- **WHEN** a value is already unknown
- **THEN** its clear action is disabled and nothing is recorded

#### Scenario: Access has no separate clear action
- **WHEN** the player records Lightkeeper access for the first time
- **THEN** the goal offers Undo and no Clear action, and Undo returns the recorded value to unset
