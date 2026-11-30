## ADDED Requirements

### Requirement: A fenced entry writes only to the wipe it was shown for
An entry, undo or redo MAY carry a fence naming the game mode and the wipe the player saw. A fenced entry SHALL append nothing and record no failure when the effective mode has changed since it was made, even back to the same mode, or its wipe is no longer active, both checked when it is admitted and again in the write queue. With no wipe in the fence, it SHALL create a wipe only if the mode still has none. An entry without a fence SHALL behave as before.

#### Scenario: Wipe changed before a fenced entry
- **GIVEN** the player saw PvP wipe W1, and PvP's active wipe is now W2 while the read of W2 has not finished
- **WHEN** a fenced entry for W1 sets task T finished
- **THEN** neither W1 nor W2 gains an event, and no failure is recorded for T

#### Scenario: Wipe changed while the entry was queued
- **GIVEN** a fenced entry for W1 was admitted and waits behind another write
- **WHEN** the active wipe changes to W2 before the entry runs
- **THEN** the entry appends nothing and is reported as dropped, not failed

#### Scenario: Mode changed while the entry was queued
- **GIVEN** a fenced PvP entry was admitted and waits behind another write
- **WHEN** the effective mode changes to PvE, or to PvE and back to PvP, and PvP's wipe stays active
- **THEN** the entry appends nothing and is reported as dropped

#### Scenario: Fenced undo of a replaced record
- **GIVEN** a fenced undo names the manual record the player saw
- **WHEN** a newer record has replaced it before the undo runs
- **THEN** nothing is compensated and the undo reports a conflict

#### Scenario: First fenced entry with no wipe
- **GIVEN** seasonal mode has no active wipe and the fence names no wipe
- **WHEN** a fenced entry sets task T started
- **THEN** seasonal gains an active wipe holding that one manual event

#### Scenario: Wipe created but the entry failed
- **GIVEN** a fenced first entry created seasonal wipe W1 and then failed to append
- **WHEN** the result is reported
- **THEN** the failure names W1 as the wipe this entry created, and a fenced retry for W1 may append only to W1

#### Scenario: Fenced first entry whose wipe creation fails
- **GIVEN** seasonal mode has no active wipe and a fenced entry names no wipe
- **WHEN** creating the wipe fails
- **THEN** seasonal still has no active wipe, no event is recorded, and the failure names seasonal with no wipe, so a fenced retry may create a wipe only if seasonal still has none

#### Scenario: Entry finished after a mode round trip
- **GIVEN** a fenced PvP entry is already being written when the mode changes to PvE and back to PvP
- **WHEN** the write fails
- **THEN** the failure carries the epoch it was submitted with, so it is not recorded as the task's failure or shown anywhere, and a retry built from it appends nothing

#### Scenario: Entry without a fence
- **WHEN** Settings sets task T finished with no fence
- **THEN** the event is appended to the mode's active wipe exactly as before this change
