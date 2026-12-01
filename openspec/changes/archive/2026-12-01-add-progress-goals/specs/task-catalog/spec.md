# Task catalog delta

## MODIFIED Requirements

### Requirement: Traders and their loyalty levels are retained
The task catalog SHALL keep, from the `traders` dataset the refresh already downloads, each trader's tarkov.dev ID, English display name, normalized name and loyalty level numbers in ascending order. Level zero SHALL be retained when listed. Building it SHALL NOT make another request. A trader with absent or malformed levels SHALL keep its levels as unknown without rejecting the refresh.

#### Scenario: Traders with levels
- **WHEN** a refresh's traders dataset lists Prapor with levels 1 to 4 and Fence with levels 0 to 2
- **THEN** the task catalog's Prapor has levels 1, 2, 3, 4 and Fence has 0, 1, 2, and the refresh made the same requests as before

#### Scenario: Malformed levels
- **WHEN** a trader arrives with `levels` missing, or with a level whose number is not a nonnegative whole number
- **THEN** that trader's levels are unknown, the other traders keep theirs and the refresh succeeds

#### Scenario: Duplicate level numbers
- **WHEN** a trader lists level 2 twice
- **THEN** that trader's levels are unknown and the refresh succeeds

## ADDED Requirements

### Requirement: Trader levels retain their catalog requirements

Each valid trader level SHALL retain `requiredPlayerLevel`, `requiredReputation` and `requiredCommerce` from the existing trader download. Absent or malformed values SHALL be unknown independently, without losing the level or rejecting the refresh. Commerce zero SHALL mean no commerce requirement, distinct from an unknown value.

#### Scenario: Known level requirements
- **WHEN** a trader level lists required player level 15, reputation 0.20 and commerce zero
- **THEN** its three requirements are retained on that level and commerce is known to have no requirement

#### Scenario: Partial requirements
- **WHEN** a valid level lists reputation zero, a malformed player level and no commerce value
- **THEN** the level and zero reputation are retained, player level and commerce are unknown, and the refresh succeeds

#### Scenario: Positive commerce in legacy data
- **WHEN** a valid level in a trader fixture lists positive commerce
- **THEN** that amount remains a known catalog value, not zero or unknown

### Requirement: Stored trader levels retain requirements compatibly

The existing catalog format SHALL restore each trader's level requirements. A snapshot with only level numbers SHALL still load with those numbers and unknown requirements. The stored format version and the treatment of a damaged progress block SHALL remain unchanged.

#### Scenario: Round trip
- **WHEN** a snapshot with trader levels that include zero commerce, positive commerce and unknown commerce is restored
- **THEN** each level keeps its own values, including the distinction between zero and unknown

#### Scenario: Older level-only catalog
- **WHEN** a snapshot stored before trader requirements were kept is loaded
- **THEN** its traders, loyalty level numbers and other facts are unchanged and the new requirements are unknown until a refresh supplies them
