# Task log progress delta

## MODIFIED Requirements

### Requirement: Task messages become log-sourced task-state events
Each task-started, task-failed and task-finished notification SHALL become one log-sourced task-state event per wipe. Targrid SHALL store the task ID as logged, whether or not the catalog knows it. The event SHALL use its selected record's header time in UTC milliseconds and a deterministic cycle-specific ID. Existing push IDs, times and event bodies SHALL NOT change.

#### Scenario: Task finished
- **WHEN** a task-finished message for task `5936d90786f7742b1420ba5b` logged at 2026-11-12 18:40:00.125 local time is recorded in PvP's wipe
- **THEN** PvP's current state for that task is finished, from a log-sourced event whose time is that local instant in UTC milliseconds

#### Scenario: Unknown task ID
- **WHEN** a task-started message names a task ID that the PvP task catalog does not hold
- **THEN** the event is recorded with that task ID

#### Scenario: Identity over budget
- **WHEN** a record's derived event ID is longer than the progress identity budget
- **THEN** that message is not recorded, it is counted as skipped, and the other messages of the batch are recorded

#### Scenario: Replay recovers backend-only quest states
- **WHEN** a Seasonal replay into the active wipe finds a backend-only finish for Hot Wheels, a backend-only start for Swift Retribution, a backend-only failure with no newer evidence, and a backend-only failure older than a saved finish
- **THEN** the same wipe records the four log-sourced events; Hot Wheels is finished, Swift Retribution is started, the task with only failure evidence is failed, the newer finish still wins, and a task with no evidence remains unknown

### Requirement: A message without a known mode is skipped
A task copy logged before any session mode in its folder, or after a mode Targrid does not recognise, SHALL NOT be recorded from that copy. It SHALL be counted as skipped for no mode, never assigned to the app's selected mode or another folder's mode.

#### Scenario: Message before the mode line
- **WHEN** either task log has a task-finished message logged before the folder's first session-mode line
- **THEN** no event is recorded from that copy and the run result counts one record skipped for no mode

#### Scenario: Unrecognised session mode
- **WHEN** a folder logs a `Session mode:` line whose value Targrid does not recognise, then a task-started message
- **THEN** no event is recorded, the message is counted as skipped for no mode, and no cycle is created

#### Scenario: Mode changes within a folder
- **WHEN** session mode PvP is logged, a task-started message follows, then session mode PvE is logged and a distinct task-started message follows
- **THEN** the first notification is recorded in PvP's wipe and the second in PvE's wipe

### Requirement: Live task messages are recorded as they are read
Task observations published by the raid lifecycle from the live log folder SHALL be recorded during raids and outside them. Unrelated notifications SHALL keep publication order; copies of one notification in a read SHALL be considered together. A failed write SHALL be reported until the next successful write, and SHALL NOT stop later messages from being recorded.

#### Scenario: Live task start
- **WHEN** session mode PvE is logged and a task-started message is then read from the live folder
- **THEN** PvE's current state for that task becomes started

#### Scenario: Store busy or failing
- **WHEN** recording a live message fails with a storage failure and the next live message succeeds
- **THEN** the first message is not recorded, the failure is shown until the second is recorded, and the second message is recorded

#### Scenario: One conflicting record in a live batch
- **WHEN** a live batch holds three task messages and the store rejects one of them as conflicting
- **THEN** the other two are recorded and the rejected one is reported as not saved

#### Scenario: First upgraded live read finds a prior push event
- **WHEN** one live read after upgrade sees a backend copy with an earlier header than its push mirror and the push event is already saved
- **THEN** no backend event is appended and the wipe revision is unchanged

## ADDED Requirements

### Requirement: A task notification found in both logs is recorded once
Targrid SHALL match copies by the message ID within their session folder, not by quest or time. With both eligible copies in one read and no saved event, the push copy supplies the ID and time. Once saved, a later copy SHALL NOT change the event's ID, timestamp, mode or wipe revision. Replaying into a fresh cycle of the recorded mode SHALL still be able to record the notification once.

#### Scenario: Mirrored notification already recorded before the upgrade
- **WHEN** replay finds backend and push copies with the same message ID and different header times, and the old push event is already in the wipe
- **THEN** the old push event stays unchanged, no backend duplicate is appended, and repeating the replay leaves the ledger revision unchanged

#### Scenario: The initial live push snapshot cannot be read
- **WHEN** live binding finds the push log but cannot read its initial snapshot, and reads the backend mirror of a push event already saved
- **THEN** the Raid logs line reports the push failure, and the backend copy is not recorded before the push snapshot is read or appended as a duplicate afterward

#### Scenario: Both eligible copies first seen together
- **WHEN** a first read sees both eligible copies with the same message ID and header times a few milliseconds apart, and neither is in the ledger
- **THEN** one event is saved with the push identity and header time

#### Scenario: A copy arrives on a later read or after restart
- **WHEN** either eligible copy is saved first and the other copy is read later, in both arrival orders and including across a restart
- **THEN** the ledger still holds one event, with the originally recorded identity and header time, and the duplicate does not advance revision

#### Scenario: Same quest but different notification
- **WHEN** two notifications have the same quest ID, type and header time but different message IDs
- **THEN** each is a separate event

#### Scenario: Mirrored headers straddle a mode change
- **WHEN** two copies of one notification have different attributed modes and one is already saved
- **THEN** the later copy is not recorded in the other mode's wipe

#### Scenario: Contradictory copies
- **WHEN** a second copy uses a saved message ID for a different task or state in the same folder
- **THEN** the conflict is reported, the prior event is unchanged, and the conflicting copy contributes no event

#### Scenario: Same notification replayed into a fresh cycle
- **WHEN** a new wipe for the recorded mode includes a folder whose notification is already saved in a previous cycle
- **THEN** one event is saved in the new cycle with the same selected record and time, and the previous cycle is unchanged
