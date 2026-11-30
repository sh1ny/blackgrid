# Task catalog item rewards

## ADDED Requirements

### Requirement: Task item rewards retain phase and quantity

The catalog SHALL keep the start and finish item grants from the existing mode's tasks dataset, in source order within each phase, including repeated items. An absent or malformed list or unusable item ID SHALL make that phase unknown. A valid item ID with an absent or invalid quantity SHALL retain the item with unknown quantity. An empty list SHALL mean no item grants. These facts SHALL NOT cause another request or reject a refresh.

#### Scenario: Start and finish items from the existing dataset
- **WHEN** a task lists start and finish item grants, including repeat grants, alongside trader stock unlocks, and shares an objective ID with another task
- **THEN** each phase retains exactly its ordered item IDs and positive whole quantities, including the repeats, and no stock unlock is retained as an item grant

#### Scenario: Bad reward data stays local to its phase or quantity
- **WHEN** a task's start list is missing or malformed, or contains an unusable item ID, and its finish list contains a valid item ID with a missing or invalid quantity
- **THEN** the start grants are unknown, the finish item is kept with unknown quantity, and the task and catalog still load

#### Scenario: Empty item list is known
- **WHEN** a task lists an empty start item list and has no finish reward data
- **THEN** the start phase has no item grants and the finish phase is unknown

### Requirement: Stored catalogs retain item rewards compatibly

The existing stored catalog format SHALL restore start and finish item grants without changing their phase, order or quantity. A catalog stored without these fields SHALL load with both phases unknown and its existing task facts unchanged. The existing rule for damaged stored catalogs SHALL remain in force.

#### Scenario: Item grants survive a round trip
- **WHEN** a catalog with known and unknown reward quantities and repeated grants, including a rewarding task that shares an objective ID with another task, is stored and loaded
- **THEN** it restores the same items, phases, order and quantities

#### Scenario: Older catalog remains usable
- **WHEN** a version-one stored catalog has tasks without the new reward fields
- **THEN** the task catalog still loads with the same task IDs, prerequisites and flags, with both reward phases unknown

#### Scenario: Malformed stored reward field
- **WHEN** a version-one stored catalog has a task whose stored reward list has the wrong shape
- **THEN** restoring the progress catalog fails with a format error, as for any other malformed stored task field
