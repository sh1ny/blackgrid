# Manual progress delta

## MODIFIED Requirements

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
