# Audio Alerts Delta

## MODIFIED Requirements

### Requirement: Quest items reminder fires once per queue for item objectives on the map
The quest items alert SHALL fire at most once per queue, on the map-known transition, when a started task has an objective that is not done, is of type plant item, plant quest item, mark or hand over quest item, and is on that map. It SHALL NOT read or guess the player's inventory.

#### Scenario: A plant objective on the queued map
- **WHEN** a started task has an unfinished plant-item objective on Customs and the map known while queuing is Customs
- **THEN** "Check your quest items" plays once for that queue

#### Scenario: Objective already done
- **WHEN** the only matching objective on the queued map is done
- **THEN** the quest items alert does not play

#### Scenario: Map changes in the same queue
- **WHEN** a second map-known transition arrives in the same queue after the alert already played
- **THEN** the quest items alert does not play again

#### Scenario: Unknown map
- **WHEN** the map-known transition names no supported map
- **THEN** the quest items alert does not play

#### Scenario: Map or quest data unavailable
- **WHEN** the queued map's quest-data identity, the quest data or the active mode's local progress is unavailable
- **THEN** the quest items alert does not play, and the Alerts section says the quest items reminder waits for map, quest or progress data

#### Scenario: Map data arrives after the queue identifies the map
- **GIVEN** the quest items reminder is waiting for the queued map's data, and the quest data and active-mode progress are available
- **WHEN** the queued map's data becomes available
- **THEN** the Alerts section clears the waiting note without another source changing, and the quest items alert does not play for the earlier transition
