## MODIFIED Requirements

### Requirement: Only a fresh raid ending starts a cleanup

Cleanup SHALL require a live original raid start and a fresh ending after opt-in. Replay, reconnect-only reconstruction and matching aborts SHALL NOT qualify. Apply the audio alerts freshness rule to the ending, or only to the publishing queue after a client restart. The actual restart end sets the screenshot window and SHALL be between opt-in and the clock reading at receipt, inclusive. Cleanup SHALL durably claim the original start before its first move and SHALL NOT move files for a repeated claim.

#### Scenario: A live raid ends
- **WHEN** Blackgrid observes a raid start live and cleanup is on when that raid ends fresh
- **THEN** a cleanup of that raid's screenshots starts

#### Scenario: A raid ended by a client restart
- **WHEN** Blackgrid observed the raid start live, cleanup is on, the game restarted, the player reached the menus at 14:40:00 and entered the queue at 14:45:00, and the ending arrives at 14:45:01
- **THEN** a cleanup of that raid's screenshots starts

#### Scenario: Raid ending logged in the future
- **WHEN** cleanup is on and a live raid's normal ending has a log time later than the clock reading
- **THEN** no cleanup starts and no file is moved

#### Scenario: Restart queue logged in the future
- **WHEN** cleanup is on, a client restart ends a live raid, its publishing queue has a future log time, and another queue with a fresh log time later arrives
- **THEN** neither queue starts cleanup for that raid and no file is moved

#### Scenario: Actual restart ending logged in the future
- **WHEN** cleanup is on and the actual end of a live raid interrupted by a client restart has a future log time, but its publishing queue has a fresh log time
- **THEN** no cleanup starts and no file is moved

#### Scenario: Replay at start-up
- **WHEN** cleanup is on and Blackgrid starts and replays a session folder containing an ended raid, even if it ended less than 30 seconds ago
- **THEN** no cleanup starts and no file is moved

#### Scenario: Blackgrid opens mid-raid
- **WHEN** Blackgrid starts while a raid is in progress, including when it reconstructs that raid from a later reconnect
- **THEN** that raid's screenshots stay in the folder when it ends

#### Scenario: Switched on after the raid ended
- **WHEN** a raid ends while cleanup is off, and its ending is delivered after the player switches cleanup on
- **THEN** no cleanup starts for that raid

#### Scenario: Matching aborted
- **WHEN** cleanup is on and a queue ends without a raid
- **THEN** no cleanup starts

#### Scenario: The same raid ends again
- **WHEN** a raid-ended transition arrives for a raid that was already cleaned up
- **THEN** no second cleanup starts
