# Quest planning delta

## ADDED Requirements

### Requirement: Only recorded finishes count toward known quest goals

For Kappa and Lightkeeper separately, the rules SHALL report the catalog's known-required and unchecked counts and the number of known-required quests recorded finished in that mode's current progress. An absent progress projection SHALL leave finished counts unknown. The rules SHALL NOT require a valid prerequisite graph or evaluate task availability.

#### Scenario: Finished quests on frozen data
- **WHEN** each frozen mode catalog is paired with recorded finishes
- **THEN** each goal's required and unchecked totals match its source flags, and only recorded finishes with that goal's true flag count toward it

#### Scenario: Finishing a quest with an unchecked goal flag
- **GIVEN** a catalog of exactly three quests: A recorded finished with Kappa unknown and Lightkeeper true; B recorded finished with Kappa false and Lightkeeper false; C recorded failed with Kappa true and Lightkeeper unknown
- **WHEN** the rules count progress
- **THEN** Kappa reports 0 finished of 1 required with 1 unchecked, and Lightkeeper reports 1 finished of 1 required with 1 unchecked

#### Scenario: Progress is unreadable
- **WHEN** the catalog is available but the current mode's progress projection is not
- **THEN** the catalog totals are unchanged and the finished count for each goal is unknown, not zero or carried over from a previous wipe

### Requirement: Next loyalty comes from the recorded level and catalog

For each trader with at least two known loyalty levels, the rules SHALL use the player's recorded level and select the next listed level in ascending order. They SHALL return that level's player-level and standing thresholds, including unknowns. Standing SHALL remain unchecked even with a zero threshold. Catalog commerce SHALL NOT affect the result.

#### Scenario: Next catalog level
- **WHEN** the recorded loyalty is 1, the next listed level is 2 with player level 15 and standing 0.20, and later levels have different thresholds
- **THEN** the result gives current level 1, target level 2, required player level 15 and required standing 0.20 unchecked

#### Scenario: Unknown loyalty is not level one
- **WHEN** recorded loyalty is absent or not one of that trader's listed levels
- **THEN** current loyalty is unknown and there is no target or requirement claim

#### Scenario: Highest known loyalty
- **WHEN** recorded loyalty is the last of the trader's listed levels
- **THEN** the current level is shown as the highest listed level with no target or requirements

#### Scenario: Zero and absent thresholds
- **WHEN** a next level has zero required standing and no required player level in the catalog
- **THEN** its standing threshold is zero and unchecked, and its required player level is unknown
