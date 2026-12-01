# manual-progress Specification

## Purpose

Lets the player enter their own progress for a game mode by hand (level, faction, edition, trader loyalty, built hideout stations and task states) and undo it, as manual events in that mode's active local wipe.

## Requirements

### Requirement: Manual entries are manual events in the mode's active wipe
Each manual entry SHALL append one manual-sourced event to the chosen mode's active wipe, with a new random event ID, the device ID and the current UTC time in milliseconds, except for Redo's ordering floor specified below. It SHALL NOT write to another mode or wipe. The store's ordering SHALL decide between it and log events: newer log evidence beats it, and it beats older log evidence.

#### Scenario: Set level
- **WHEN** the player sets PvE level 34 and PvE has an active wipe
- **THEN** that wipe has one new manual event setting the player's level to 34, and PvE's current level is 34

#### Scenario: Newer log event beats the edit
- **WHEN** the player sets task T to failed by hand at 18:00 and the logs record T finished at 18:05
- **THEN** T's current state is finished and its source is the game logs

#### Scenario: Edit beats older log evidence
- **WHEN** the logs recorded task T started at 17:00 and the player sets T to finished by hand at 18:00
- **THEN** T's current state is finished and it shows as set by hand

#### Scenario: Other mode unchanged
- **WHEN** the player sets PvP level 20
- **THEN** PvE and seasonal progress gain no event

### Requirement: The first entry creates a wipe when none is active
When the chosen mode has no active wipe, an entry SHALL first create a new progress cycle for that mode and make it the active wipe, with no log folder read and a start date that is the earlier of today's local date and the current game-log session folder's date (today when no folder is known), then record the entry. A failed creation SHALL record nothing and SHALL report the failure.

#### Scenario: No wipe yet
- **WHEN** seasonal mode has no wipe, no session folder is known and the player sets faction USEC on 2026-11-13
- **THEN** seasonal has an active wipe starting 2026-11-13 with no folder read, holding one manual event setting faction to USEC

#### Scenario: Session began before midnight
- **WHEN** the live session folder is dated 2026-11-12 23:10, PvE has no wipe and the player sets their level at 00:30 on 2026-11-13
- **THEN** PvE's new wipe starts 2026-11-12, and later task messages from that session folder are recorded in it

#### Scenario: Creation fails
- **WHEN** creating the cycle fails
- **THEN** seasonal still has no active wipe, no event is recorded and the failure is shown

### Requirement: Player values are bounded
The player SHALL be able to set their level to a whole number from 1 to 79, their faction to BEAR or USEC, and their edition to one of the editions the availability rules know: Standard, Left Behind, Prepare for Escape, Edge of Darkness and Unheard. Values outside these SHALL NOT be recorded.

#### Scenario: Edition chosen
- **WHEN** the player chooses Edge of Darkness for PvP
- **THEN** PvP's current edition is `edge-of-darkness`

#### Scenario: Level out of range
- **WHEN** the player enters level 0, 80 or a non-number
- **THEN** no event is recorded and the field says the level must be from 1 to 79

### Requirement: Trader loyalty uses the trader's real levels
The player SHALL be able to set the loyalty level of each trader in the mode's task catalog that has more than one loyalty level, to one of that trader's level numbers. A listed zero SHALL be a level, not an unset value. Traders with one level SHALL NOT be listed. Without a task catalog for the mode, or without its trader levels, loyalty entry SHALL be unavailable with that reason.

#### Scenario: Fence bounded
- **WHEN** the catalog lists Fence with levels 0 to 2
- **THEN** Fence's picker offers 0, 1 and 2 only
- **AND** choosing 0 records a zero level, while clearing makes the value unknown

#### Scenario: Trader without level zero
- **WHEN** the catalog lists a trader with levels 1 to 4
- **THEN** the loyalty picker does not offer 0, and a request to record 0 for that trader does not append an event

#### Scenario: Single-level trader
- **WHEN** the catalog lists Lightkeeper with one level
- **THEN** Lightkeeper is not listed

#### Scenario: No task catalog
- **WHEN** the mode's catalog has no task catalog
- **THEN** loyalty, station and task entry say the task data is not loaded yet, and level, faction and edition can still be set

### Requirement: Hideout station levels run from not built to the highest level
The player SHALL be able to set each hideout station of the mode's task catalog to not built (level 0) or one of its level numbers. Not built SHALL be recorded as 0, distinct from unknown.

#### Scenario: Station built
- **WHEN** the player sets Medstation to level 2 and the catalog lists levels 1 to 3
- **THEN** Medstation's current level is 2

#### Scenario: Not built versus unknown
- **WHEN** the player sets Library to not built, and has never set Booze generator
- **THEN** Library's current level is 0 and Booze generator's is unknown

### Requirement: Task states can be overridden by search
The player SHALL be able to search the mode's tasks by name, case-insensitively, and set a task to not started, started, failed or finished. Each task SHALL show its current state and whether it came from the game logs or was set by hand. Not started SHALL be recorded as unset.

#### Scenario: Override a missed task
- **WHEN** the player searches "debut", picks Debut, which has no state, and sets it to finished
- **THEN** Debut's current state is finished and it shows as set by hand

#### Scenario: No match
- **WHEN** the search matches no task name
- **THEN** the list says no task matches and nothing is recorded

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

### Requirement: The last manual change of a value can be undone and redone
Manual non-undo winners SHALL offer guarded store Undo to the preceding value or unknown. Undo winners SHALL offer Redo: a new manual edit restoring the removed value, then offering Undo. Redo alone SHALL apply the floor `max(now, undo.occurredAtMs + 1)`, with `now` in UTC milliseconds and that undo verified as winner. An undo SHALL never be undone. Log winners and values without events SHALL offer neither. Stale Undo SHALL report conflict without recording an event.

#### Scenario: Undo a level change
- **WHEN** the level went from 30 to 34 by hand and the player undoes
- **THEN** the current level is 30 and both earlier events remain in the history

#### Scenario: Redo after undo
- **WHEN** the level went from 30 to 34 by hand, the player undoes and then chooses Redo
- **THEN** the current level is 34 again, shown as set by hand with Undo offered, and the history holds the original edit, the undo and the new edit

#### Scenario: Undo after redo
- **WHEN** after that redo the player chooses Undo
- **THEN** the current level is 30 and the control reads Redo

#### Scenario: Redo after clock rollback
- **WHEN** the level went from 30 to 34 by hand, the player undoes, the clock moves back before the edit's time and the player chooses Redo
- **THEN** the current level is 34, the redo event sorts strictly after the verified undo winner, and Undo is offered again

#### Scenario: Redo within the same millisecond
- **WHEN** the player chooses Redo while the clock still reads the undo event's occurrence time
- **THEN** the undone value becomes current regardless of random event-ID ordering, with a redo occurrence time strictly after that undo

#### Scenario: Winner came from the logs
- **WHEN** task T's current state was recorded from the game logs
- **THEN** T offers no undo

#### Scenario: Stale undo
- **WHEN** a log event replaces T's manual state after it was shown and the player then undoes
- **THEN** the undo reports that the value changed, records nothing and the shown state refreshes

### Requirement: Entry failures are visible and change nothing
Entries SHALL wait their turn behind other local progress work, including replay, and SHALL NOT be refused for it. A busy store, a storage failure or an unavailable wipe SHALL record nothing and SHALL show its reason, without automatic retry. While local progress is not loaded, or the mode's wipe is unavailable, entry SHALL be disabled with that reason. Manual entry SHALL stay possible during raids.

#### Scenario: Entry during replay
- **WHEN** a PvE replay is reading folders and the player sets their PvE level to 40
- **THEN** the level event is recorded between the replay's writes and PvE's level shows 40

#### Scenario: Storage failure
- **WHEN** the store reports a storage failure or busy for an entry
- **THEN** the entry shows that reason, records nothing and keeps the previous value shown

#### Scenario: Damaged wipe
- **WHEN** PvE's wipe history is unavailable
- **THEN** PvE entry is disabled with the reason that its wipe cannot be read

#### Scenario: Local progress not loaded
- **WHEN** local progress failed to load at launch
- **THEN** entry is disabled for every mode with the reason that local progress could not be loaded, and no wipe is created

#### Scenario: During a raid
- **WHEN** the raid lifecycle phase is in raid and the player sets a trader's loyalty
- **THEN** the event is recorded

### Requirement: Shown values follow the store
The shown values SHALL be the current values of the mode's active wipe, read again after each entry, undo, log event, replay, new wipe or catalog change for that mode. Values of IDs the catalog no longer lists SHALL be kept in the store and not shown.

#### Scenario: Log event arrives
- **WHEN** the Your progress part is open on PvE and the logs record a task finished
- **THEN** that task shows finished from the game logs without reopening Settings

#### Scenario: New wipe
- **WHEN** the player starts a new PvE wipe
- **THEN** every PvE value shows unknown until set again or replayed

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

### Requirement: Quest state follows a confirmed official ID

For a matched quest the quest views SHALL read task state under the provisional and official IDs as one history in the matching mode's active wipe. The existing event order SHALL decide the winner, including explicit clears. Original events SHALL remain unchanged. New state changes and compensations SHALL use the official ID. Objective registers SHALL NOT be remapped.

#### Scenario: An older quest state remains on the official quest
- **WHEN** a missing quest was marked finished and subsequently matches its official ID
- **THEN** the official quest shows finished from the original manual event, including after reopening, and the handoff does not append another event

#### Scenario: Newer upstream evidence and clears still win
- **WHEN** an official state has a newer occurrence or higher existing tie-break than a provisional state, or an explicit unset wins across the two keys
- **THEN** the quest shows that winning state or not started, rather than preferring either identity

#### Scenario: A quest edit was already queued as the ID changed
- **WHEN** a task edit for the provisional ID is waiting in the progress queue and its current catalog binds it to the official ID before the edit runs
- **THEN** the edit writes once to the official ID or is dropped by the existing mode/wipe fence, and is never written to a different quest or wipe

#### Scenario: Another mode, wipe, or objective has records
- **WHEN** the same task key exists in another mode or wipe, or a corrected objective has a manual count
- **THEN** only task state for the matching mode's active wipe is joined; the other scopes and all objective records remain unchanged

### Requirement: Undo and Redo follow both quest identities

The quest control SHALL offer Undo or Redo for its winning event across both IDs, under the same rules as other task state. Undo SHALL restore the preceding value across both IDs, or unset. Redo SHALL restore the value the undo removed. A superseded displayed edit SHALL NOT be undone even when the newer winner has the other ID. A changed pair SHALL cause a queued Undo or Redo to report conflict without writing.

#### Scenario: Undo and Redo span both quest keys
- **WHEN** an official quest's winning manual change was recorded under either key, with the preceding state under the other key
- **THEN** Undo restores that preceding value, Redo restores the removed value, and both operations preserve the original event history

#### Scenario: A newer event under the other key replaces the shown winner
- **WHEN** the player requests Undo for a shown manual event after an event under its other key became the winner
- **THEN** Undo appends nothing and the control shows the newer state

#### Scenario: The identity pair was withdrawn before the undo ran
- **WHEN** a queued Undo or Redo enters the progress queue after its shown identity pair changed or is no longer accepted
- **THEN** the operation reports a conflict and appends no event under either key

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
