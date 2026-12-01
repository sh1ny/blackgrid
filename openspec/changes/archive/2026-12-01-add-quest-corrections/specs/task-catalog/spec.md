# Task Catalog Delta

## ADDED Requirements

### Requirement: Quest corrections come from recorded task screen observations

Targrid SHALL load a bundled, versioned corrections file. Each active entry SHALL name one game mode, a stable Targrid provisional key, the game version and the observation date. Only facts the owner entered by hand from the game's task screen SHALL be eligible for real entries. The app SHALL NOT read the game, screenshots or a third-party source to obtain corrections, or make another catalog request for them. Synthetic examples SHALL stay outside the production asset bundle.

#### Scenario: An owner observation is scoped to one mode
- **WHEN** the file contains a valid PvE entry and both PvE and PvP catalogs load
- **THEN** only PvE's quest view incorporates that entry and the existing catalog requests are unchanged

#### Scenario: Unreadable corrections leave source data available
- **WHEN** the file cannot be loaded or is structurally invalid, including an unsupported version or invalid observation date
- **THEN** the underlying upstream snapshot still loads and catalog diagnostics report that the corrections were not applied

#### Scenario: An example is not a production correction
- **WHEN** the production asset and the documented synthetic example are checked
- **THEN** the example is not bundled and none of its synthetic keys appear in the production corrections file

### Requirement: Correction keys fit the progress ledger

Targrid SHALL reserve `local-quest:` for its provisional quest keys and use slugs of at most 96 lowercase ASCII letters, digits or hyphens. Authored objective keys SHALL combine the quest key with a slash and a slug under the same limit. Neither kind of key SHALL exceed the ledger's encoded identity budget.

#### Scenario: An authored objective uses the full slug length
- **WHEN** a missing quest and an authored objective each use a valid 96-character slug
- **THEN** the quest and objective keys remain distinct, have the reserved namespace and fit the ledger's encoded identity budget

#### Scenario: A correction key exceeds the slug limit
- **WHEN** an active or retired quest or an authored objective has a slug longer than 96 characters
- **THEN** the file is reported invalid and the source catalog is left intact

### Requirement: Quest corrections change the quest view without changing its source snapshot

Targrid SHALL derive the quest view from the validated mode snapshot and matching entries on both fresh and cached loads. A correction for a known ID SHALL replace only its corrected facts. A missing quest SHALL appear once under its provisional key. Keep/sell, raid timers and spoken reminders SHALL keep using the upstream snapshot and raw progress for official IDs.

#### Scenario: A corrected quest replaces the original once
- **WHEN** a correction names an upstream quest and supplies a different observed fact
- **THEN** the quest view contains one quest at that ID with the corrected fact and its uncorrected fields retained, while the stored snapshot and item requirements retain the upstream facts

#### Scenario: A missing quest appears once on cached and fresh loads
- **WHEN** the same mode's cached and fresh snapshots do not contain a match for the missing quest
- **THEN** each quest view contains one copy at its provisional key and unobserved prerequisite and unlock information is not inferred

#### Scenario: The upstream task catalog is not usable
- **WHEN** a cached snapshot has no usable task catalog
- **THEN** the item snapshot loads, the mode has no quest catalog, no provisional quest or alias is published, and catalog diagnostics report that corrections were not applied because task data is unavailable

#### Scenario: Advice keeps raw task state after a handoff
- **WHEN** a provisional quest marked finished matches its official ID
- **THEN** quest views show finished while item advice evaluates the official ID's own recorded state

#### Scenario: Spoken quest reminders do not use joined state
- **WHEN** the quest-item reminder checks an official qualifying objective and the only started state is under the matching provisional quest key
- **THEN** the quest views show the quest as started, but the spoken reminder does not fire for that objective

### Requirement: Matched quests take their official identity once

For a missing quest, Targrid SHALL match a unique English title and trader in that mode, ignoring letter case and runs of whitespace; a known faction SHALL narrow the match. An explicitly pinned ID SHALL take precedence over title matching. An ambiguous match SHALL NOT create another quest, apply a patch, or move progress. A retired mapping SHALL preserve the provisional-to-official identity after the active entry is removed.

#### Scenario: Source adds the previously missing quest
- **WHEN** a source catalog has one matching official quest for an active missing entry
- **THEN** only the official quest and its source facts are visible, the provisional key resolves to it, and diagnostics report that the source has caught up

#### Scenario: Source matches the corrected facts
- **WHEN** all facts supplied by an active known-ID correction already match the upstream quest
- **THEN** that quest stays unchanged, appears once and is reported as caught up

#### Scenario: Source has ambiguous matches
- **WHEN** multiple source quests match the title, trader and any specified faction, and no official ID is pinned
- **THEN** the existing upstream quests are unchanged, no provisional copy or mapping is emitted, and diagnostics name the entry and candidate IDs for review

#### Scenario: The owner resolves a same-title collision
- **WHEN** the owner pins a catalog ID present in the mode for the missing entry
- **THEN** only that ID receives its provisional history, without changing any other same-title quest

#### Scenario: An upgrade skips the release that first showed the match
- **WHEN** the file contains a retired mapping instead of the active missing entry and the source catalog contains its official ID
- **THEN** the official quest is shown without provisional quest data and the mode still resolves the old key to that ID

#### Scenario: A pinned match or a patch target is absent
- **WHEN** the entry explicitly names an official ID absent from the source catalog for its mode
- **THEN** no title fallback is taken and catalog diagnostics report the missing target; a still-active missing entry can remain provisional, but a patch or retired entry cannot create a task
