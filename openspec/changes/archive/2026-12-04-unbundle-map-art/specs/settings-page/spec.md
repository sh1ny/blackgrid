# Settings page delta

## MODIFIED Requirements

### Requirement: Maps shows artwork installation progress

Maps SHALL offer artwork installation separately from Refresh map data and name tarkov.dev and GitHub before a player starts it. It SHALL show each map's installation progress and current availability in words. After failure it SHALL explain what is still usable and offer an explicit retry.

#### Scenario: Installation in progress
- **WHEN** a map has finished and the next map is downloading or preparing
- **THEN** Maps names both maps, shows the first is ready, shows the next map's current action, and does not offer a second install while this one runs

#### Scenario: Installation fails with a usable map
- **WHEN** Labyrinth's replacement fails and its earlier verified local generation is still usable
- **THEN** Maps names Labyrinth and the failure, says the earlier map is available, and allows a retry

#### Scenario: Installation fails without a usable map
- **WHEN** Labyrinth's download fails and no local generation is usable
- **THEN** Maps names Labyrinth and the failure, says the map is unavailable, and allows a retry
