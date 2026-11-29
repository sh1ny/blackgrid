## MODIFIED Requirements

### Requirement: Only fresh log events fire alerts

A log transition SHALL count as fresh exactly when its log time is between 30 seconds before the clock reading and the clock reading itself, inclusive, when the transition is read. An alert from a log transition SHALL fire only if the transition is fresh.

#### Scenario: Live event
- **WHEN** a match-found transition logged 2 s ago is read
- **THEN** the match found alert plays

#### Scenario: Replay at startup
- **WHEN** Blackgrid starts and reads today's session folder, which holds a match found logged 20 minutes ago
- **THEN** no alert plays for it

#### Scenario: Log time in the future
- **WHEN** a match-found transition's log time is later than the clock reading
- **THEN** no alert plays for it
