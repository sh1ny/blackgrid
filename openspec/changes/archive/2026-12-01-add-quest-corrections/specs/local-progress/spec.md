# Local Progress Delta

## MODIFIED Requirements

### Requirement: Progress values are independent typed registers
The store SHALL support task state; objective absolute count and completion; hideout station level; player level, faction and edition; and trader loyalty. Each field SHALL resolve independently under its entity ID, mode and cycle. Catalog entities SHALL use tarkov.dev IDs except for Targrid's provisional quests and their locally authored objectives. An explicit unset value SHALL mean unknown, not zero or an older value. Persistence SHALL NOT decide task availability or infer one field from another.

#### Scenario: Independent objective fields
- **WHEN** objective count 4 and completion true are written separately, then count 2 is written later
- **THEN** the projected count is 2 and completion remains true; no increment or automatic completion rule runs

#### Scenario: Unset and invalid counts
- **WHEN** the latest field value is unset, or a write attempts a negative objective count
- **THEN** the field is unknown without resurrecting an older value, or the invalid write is rejected without mutation, respectively

## ADDED Requirements

### Requirement: Quest identity handoff preserves transactional undo

A guarded task-state undo MAY identify the provisional and official keys of the same quest in one mode and cycle. The caller SHALL supply only its mode's current accepted pair. The store SHALL select the winner and strict predecessor from both registers in its append transaction, and write the compensation at the official key with its original event link. It SHALL NOT alter other scopes or raw events.

#### Scenario: A scoped undo reads predecessors recorded under both keys
- **WHEN** a scoped undo names the current manual task-state winner and supplies the mode's currently accepted quest identity pair
- **THEN** the official key gains one compensation linked to the requested event, with the greatest preceding value from either key or unset when none exists

#### Scenario: A winning official value replaced the old target
- **WHEN** a scoped undo names a provisional event that has already lost to an official event in that scope
- **THEN** the transaction reports conflict and neither raw history nor winners change

#### Scenario: A quest identity pair names a different register
- **WHEN** an undo with a quest identity pair targets a non-task event or an ID outside that pair
- **THEN** it records no compensation and reports a conflict or invalid input
