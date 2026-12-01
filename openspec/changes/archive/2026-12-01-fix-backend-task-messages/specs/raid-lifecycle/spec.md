# Raid lifecycle delta

## MODIFIED Requirements

### Requirement: Each task message is published once with its mode
Each push task event SHALL publish one task transition with record identity, time, task ID, state, and latest known mode at its log time in the same folder (none if missing or unrecognised). Neither reading nor re-reading it changes the raid or record identity. Progress SHALL receive the attributed task observations from both logs grouped by read; backend observations SHALL NOT appear in the transition stream used by alerts.

#### Scenario: Task finished in the menus
- **WHEN** session mode PvP is logged, then a task-finished event for task `5936d90786f7742b1420ba5b` is applied while the phase is in menus
- **THEN** one task transition is published with that record's identity and time, that task ID, finished and mode PvP, and the phase is in menus

#### Scenario: Task message before any mode is logged
- **WHEN** a task-failed event is applied before any session mode was logged in the folder
- **THEN** the task transition is published with no mode

#### Scenario: Mode from an earlier folder is not carried
- **WHEN** session mode PvP was logged in one folder, a newer folder starts, and a task-started event is applied before that folder logs a session mode
- **THEN** the task transition is published with no mode

#### Scenario: Unrecognised mode
- **WHEN** a session mode Targrid does not recognise is logged, then a task-finished event is applied
- **THEN** the task transition is published with no mode

#### Scenario: Replay after an app restart
- **WHEN** the same session folder is read again from the start after Targrid restarts
- **THEN** each push task message is published again with the same record identity, task ID and state as before

#### Scenario: Push records recover after a mode change
- **WHEN** one scan reads PvP at 10:00 and PvE at 10:02, then a later scan recovers a task message logged at 10:01 in the same folder
- **THEN** the task transition carries PvP, matching a one-shot read of that folder rather than the latest delivered mode

#### Scenario: Only the push copy can trigger a reminder
- **WHEN** a backend task failure is read, and a push copy of it is read in a later poll
- **THEN** progress receives both copies for deduplication, and the public transition stream emits only the push failure, so the existing reminder can fire at most once for the pair

#### Scenario: Backend failure has no push copy
- **WHEN** a backend-only failure of a restartable task is read and the player later returns to the menus
- **THEN** the failure is available to progress and does not arm the failed-tasks reminder
