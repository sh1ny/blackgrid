# Quest planning delta

## ADDED Requirements

### Requirement: Lightkeeper membership needs affirmative catalog data

Lightkeeper requirements SHALL be available for a mode only when at least one task in that mode’s effective quest catalog is flagged Lightkeeper-required. Without affirmative data, Lightkeeper membership SHALL be unknown for every quest. With affirmative data, per-quest true, false and unknown flags SHALL retain their meanings. Raw flag counts and Kappa behavior SHALL remain unchanged.

#### Scenario: Lightkeeper requirements are available
- **WHEN** one quest is flagged Lightkeeper-required and another is flagged false
- **THEN** the requirements are available, the first quest’s membership is required, and the second’s is not required

#### Scenario: Seasonal unlock root missing
- **WHEN** a Seasonal-shaped catalog has no affirmative Lightkeeper flag, including when every task is flagged false, and some tasks have recorded finishes
- **THEN** Lightkeeper requirements are unavailable and every unfinished quest suggestion reports unchecked Lightkeeper membership
- **AND** raw flag counts and recorded Kappa counts still use the original flags

#### Scenario: Frozen catalogs lack affirmative data
- **WHEN** the regular, PvE and Seasonal frozen catalogs are loaded
- **THEN** Lightkeeper requirements are unavailable in each mode and raw Lightkeeper flag counts are unchanged

#### Scenario: A correction supplies the only affirmative flag
- **WHEN** a mode's upstream flags are all false and an applied correction sets one quest's Lightkeeper flag true
- **THEN** requirements are available for that mode's effective catalog, that quest is required and the others are not required

## MODIFIED Requirements

### Requirement: Suggestions explain each unfinished quest

For one mode's planning catalog and progress, the rules SHALL return one suggestion per task not classified as done, in catalog order. Each suggestion SHALL include its availability and reasons, direct prerequisite edges to dependents, and independent Kappa and Lightkeeper membership (required, not required, or unchecked). Lightkeeper membership SHALL follow the mode's requirement data availability. Unlock reasons SHALL retain accepted statuses and SHALL NOT claim the dependent is ready or that completion satisfies a different status.

#### Scenario: Reasons for a quest with direct unlocks
- **WHEN** B from another trader accepts A complete, C accepts A failed, A counts toward Kappa but not Lightkeeper, and a quest in the catalog is flagged Lightkeeper-required
- **THEN** A's suggestion contains direct edges to B and C with their accepted statuses, required Kappa and not-required Lightkeeper
- **AND** a quest that requires only B and not A does not appear among A's unlocks

#### Scenario: Missing flags and terminal tasks
- **WHEN** a locked task's Kappa flag is unknown and its Lightkeeper flag is true, and other tasks are finished or permanently failed
- **THEN** the locked task is included with its lock reasons, unchecked Kappa and required Lightkeeper
- **AND** the finished and permanently failed tasks are omitted
