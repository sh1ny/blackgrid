## MODIFIED Requirements

### Requirement: Auto follows the sampled player position
Auto SHALL initially be on for a map with extents. A known position matches an extent in its lower-inclusive, upper-exclusive height range and inside or on an edge of one rectangle in game-space X/Z, if bounded. The narrowest matching height span SHALL win. Equal spans SHALL use ascending floor ID. A known unmatched position SHALL select base. Unknown height SHALL leave the selection unchanged. When Auto is on, the latest position already received for the selected map SHALL determine the floor when that map binds.

#### Scenario: Position changes at the same height
- **WHEN** Auto is on and a Reserve position at height −9 moves from inside a command-bunker rectangle to outside every matching rectangle
- **THEN** Bunkers is selected at the first position and base at the second

#### Scenario: Height-only extent
- **WHEN** Auto is on and a Streets position at height −9 is followed by one at height 16
- **THEN** Underground is selected first and the 3rd Floor second, regardless of their horizontal coordinates

#### Scenario: Overlapping extents
- **WHEN** a position matches a wide extent and two equally narrow extents on floors `Narrow_A` and `Narrow_B`, with both floor and extent iteration order varied
- **THEN** `Narrow_A` wins in both orders

#### Scenario: Unknown height
- **WHEN** an Auto position update does not have a height
- **THEN** the current floor selection stays unchanged rather than falling back to ground

#### Scenario: Exclusive map
- **WHEN** the known position selects a non-base floor of an exclusive map
- **THEN** only the selected floor's layers are visible; on a later unmatched known position only the base floor's layers are visible

#### Scenario: Position received while the map loads
- **WHEN** positions arrive for the selected map while it loads, the latest position resolves to a non-base floor, and Auto is on
- **THEN** that floor is selected when the map binds, without waiting for another position

#### Scenario: Changing maps before the map binds
- **WHEN** a position arrives while the selected map is loading and the player switches to another map before it binds
- **THEN** the old map's position does not select a floor on the new map
