# Manual Progress Delta

## ADDED Requirements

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
