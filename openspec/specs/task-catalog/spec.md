# task-catalog Specification

## Purpose

Keeps a mode-scoped catalog of tarkov.dev tasks, objectives and hideout stations with their identities, prerequisites and requirements, so local progress, the availability rules and the quest checklist share one validated source.

## Requirements

### Requirement: Task catalog comes with each item catalog refresh

Each successful catalog refresh for a known mode SHALL build that mode's task catalog from the `tasks` and `hideout` datasets and their English dictionaries that the refresh already downloads. Building it SHALL NOT make any additional network request. The task catalog SHALL be published, stored and replaced together with that mode's item catalog, never on its own.

#### Scenario: Refresh carries the mode's tasks

- **WHEN** a PvE refresh succeeds with 499 tasks and 26 stations in its datasets
- **THEN** the PvE snapshot carries a task catalog with 499 tasks and 26 stations, and the refresh made the same requests as before this change

#### Scenario: Failed refresh keeps the last-good task catalog

- **WHEN** a refresh for a mode whose cached snapshot has a task catalog fails for any reason
- **THEN** that cached snapshot, with its task catalog, stays in use unchanged

#### Scenario: Other modes are untouched

- **WHEN** a regular-mode refresh succeeds
- **THEN** the stored PvE and seasonal snapshots and their task catalogs are unchanged

### Requirement: Task facts are retained

For each task the catalog SHALL keep:

- the tarkov.dev ID, display name and normalized name;
- the trader ID, minimum player level and faction (`Any`, `BEAR`, `USEC` or unknown);
- the Kappa-required, Lightkeeper-required and restartable flags;
- the map ID, the required prestige ID and the game-mode restriction list.

An absent or wrong-typed value SHALL be kept as unknown, never as `false`, zero or `Any`, except where the next requirement keeps today's strictness.

#### Scenario: Kappa task kept with its flags

- **WHEN** a task arrives with `kappaRequired: true`, `lightkeeperRequired: false`, `factionName: "USEC"` and `minPlayerLevel: 15`
- **THEN** the catalog task reports Kappa required, Lightkeeper not required, faction USEC and minimum level 15

#### Scenario: Missing flag stays unknown

- **WHEN** a task arrives without `lightkeeperRequired` and without `minPlayerLevel`, with `factionName: "Marauder"` and with `kappaRequired: "yes"`
- **THEN** the catalog task reports Lightkeeper unknown, minimum level unknown, faction unknown and Kappa unknown, and the refresh still succeeds

### Requirement: Already-validated task fields keep today's strictness

The fields the existing item-requirement parse already validates SHALL keep exactly their current strictness:

- `minPlayerLevel` and `factionName`;
- prerequisite statuses;
- every objective's `type`;
- the count, found-in-raid, optional and item fields of `findItem`, `giveItem`, `plantItem` and `buildWeapon` objectives.

A value that parse rejects SHALL still reject the refresh.

#### Scenario: Already-validated value rejects as today

- **WHEN** a task arrives with `minPlayerLevel: "ten"`, or an objective with no `type`, or a `giveItem` objective whose `foundInRaid` is `"yes"`
- **THEN** the refresh is rejected as invalid data, exactly as before this change, and the previous snapshot stays in use

#### Scenario: Valid values pass unchanged

- **WHEN** a task has `minPlayerLevel: 10`, `factionName: "Any"` and a `giveItem` objective with `foundInRaid: true`
- **THEN** the refresh succeeds and the catalog task reports minimum level 10, faction Any and found in raid

### Requirement: Absent lists stay unknown

An absent `taskRequirements`, `traderRequirements` or `failConditions` on a task, and an absent `stationLevelRequirements`, `traderRequirements` or `skillRequirements` on a station level, SHALL be kept as unknown, distinct from an empty list, and SHALL NOT reject the refresh. A present empty list SHALL mean none.

#### Scenario: Task without fail conditions

- **WHEN** a task arrives with no `failConditions` field
- **THEN** the catalog task reports its alternatives as unknown and the refresh succeeds

#### Scenario: Empty list means none

- **WHEN** a task arrives with `taskRequirements: []`
- **THEN** the catalog task reports no prerequisites, not unknown prerequisites

### Requirement: Prerequisites keep their accepted statuses

For each task prerequisite the catalog SHALL keep the prerequisite task ID and the full list of accepted statuses (`complete`, `active`, `failed`, or unknown for any other value), in source order. Must-be-failed prerequisites therefore stay distinguishable from completion prerequisites.

#### Scenario: Must-be-failed prerequisite

- **WHEN** a task requires task B with status `["complete", "failed"]` and task C with status `["failed"]`
- **THEN** the catalog task lists prerequisite B accepting complete or failed and prerequisite C accepting failed only

#### Scenario: Unknown status value

- **WHEN** a prerequisite's status list holds `"expired"`
- **THEN** that status is kept as unknown, the prerequisite and its task are kept, and the refresh succeeds

### Requirement: Alternatives come from task-status fail conditions

The catalog SHALL record, for each task, its alternative tasks: those named by its fail conditions of type `taskStatus`, each with its statuses. Fail conditions of any other type SHALL be kept only as their condition ID and type, and SHALL NOT be listed as alternatives.

#### Scenario: Completing another task fails this one

- **WHEN** task A has a `taskStatus` fail condition naming task B with status `["complete"]`
- **THEN** the catalog lists B as an alternative of A, accepting complete

#### Scenario: Non-task fail condition

- **WHEN** task A has a fail condition of type `extract`
- **THEN** A lists no alternative from that condition, and the condition is kept with its ID and type

### Requirement: Trader requirements keep their comparison

For each task trader requirement the catalog SHALL keep the trader ID, the requirement type (`level`, `reputation` or unknown), the comparison (`>=`, `>`, `<=`, `<`, `=` or unknown) and the numeric value (or unknown).

#### Scenario: Loyalty level gate

- **WHEN** a task requires Prapor `level` `>=` 2
- **THEN** the catalog task lists a Prapor level requirement of at least 2

#### Scenario: Unknown comparison

- **WHEN** a trader requirement has comparison `"~"`
- **THEN** the requirement is kept with an unknown comparison and the refresh succeeds

### Requirement: Objectives are retained with their checklist facts

For each task the catalog SHALL keep every objective, in source order, with its ID, type, optional flag, count, English description and map IDs. An objective of an unrecognized type SHALL be kept with its ID, an unknown type and its raw type string.

#### Scenario: Found-in-raid hand-over

- **WHEN** a task has a `giveItem` objective for 3 items found in raid
- **THEN** the catalog objective reports type give item, count 3, found in raid and its item IDs

#### Scenario: New objective type

- **WHEN** an objective arrives with type `"photograph"`
- **THEN** the objective is kept with its ID, count and description, an unknown type and raw type `photograph`, and the refresh succeeds

### Requirement: Item-bearing objectives carry their items

Item and quest-item objectives SHALL carry these facts:

| Wire types | Facts |
|---|---|
| `findItem`, `giveItem`, `plantItem`, `sellItem` | item IDs from `items`; found in raid from `foundInRaid` |
| `buildWeapon`, `useItem`, `mark` | item IDs from `item`, `useAny` or `markerItem`; found in raid unknown |
| `findQuestItem`, `giveQuestItem`, `plantQuestItem` | quest item ID from `questItem` (string or object `id`) |

An absent fact is unknown.

#### Scenario: Quest item objective

- **WHEN** a task has a `findQuestItem` objective with `questItem: "qi-1"` and no `items`
- **THEN** the catalog objective reports type find quest item with quest item `qi-1` and no item IDs

#### Scenario: Missing item fact

- **WHEN** a `useItem` objective has no `useAny`
- **THEN** the objective reports unknown item IDs and the refresh succeeds

### Requirement: Target objectives carry their targets

`taskStatus` objectives SHALL carry the task ID and statuses, `traderLevel` the trader ID and level, `traderStanding` the trader ID, comparison and value, and `skill` the skill ID and level. Every other objective type SHALL carry no facts. An absent fact is unknown.

#### Scenario: Trader standing objective

- **WHEN** a `traderStanding` objective names trader T with comparison `>=` and value 5
- **THEN** the objective reports trader T with comparison at-least and value 5

#### Scenario: Missing target fact

- **WHEN** a `traderStanding` objective has no `value`, and a `visit` objective carries `items`
- **THEN** the standing objective reports an unknown value, the visit objective carries no facts, and the refresh succeeds

### Requirement: Shared objective IDs are flagged

An objective ID that appears under more than one task SHALL be kept under each of those tasks and marked as shared, so that progress keyed by objective ID can detect the ambiguity. An objective ID that repeats within one task SHALL be an identity error.

#### Scenario: Objective shared by task variants

- **WHEN** the BEAR and USEC variants of a task both carry objective `obj-1`
- **THEN** both tasks list `obj-1`, each marked shared

#### Scenario: Repeat within a task

- **WHEN** one task lists objective `obj-2` twice
- **THEN** the refresh is rejected as invalid data

### Requirement: Hideout stations and levels are retained

For each hideout station the catalog SHALL keep its ID, display name and normalized name. For each station level it SHALL keep:

- the level ID, level number and construction time in seconds;
- the required station levels;
- the trader requirements, in the same form as task trader requirements;
- the skill requirements.

Levels SHALL be ordered by level number.

#### Scenario: Station with prerequisites

- **WHEN** Library level 1 requires Rest space level 3 and Hideout Management skill 5
- **THEN** the catalog's Library level 1 lists Rest space's station ID at level 3 and skill ID `HideoutManagement` at level 5

#### Scenario: Invalid level number

- **WHEN** a station level has level number 0 or none
- **THEN** the refresh is rejected as invalid data

### Requirement: Identities and references are validated strictly

The refresh SHALL be rejected as invalid data, keeping the last-good snapshot, when any of the following holds:

- a task, objective, station or station level lacks an ID;
- a task or station ID repeats;
- a task's trader, a prerequisite, an alternative, a `taskStatus` objective's task, a requirement's trader or a required station is not in the mode's datasets.

Map, prestige, quest item and objective item IDs, and objective traders, are not resolved by this rule.

#### Scenario: Unresolved prerequisite

- **WHEN** a task's prerequisite names a task ID that is not in the mode's tasks dataset
- **THEN** the refresh fails with the invalid-data error and the previous snapshot stays in use

#### Scenario: Unknown map ID is accepted

- **WHEN** a task names a map ID that no catalog dataset contains
- **THEN** the task keeps that map ID and the refresh succeeds

### Requirement: Display text falls back without failing

Task, objective and station display text SHALL come from the mode's English dictionaries. A missing translation SHALL fall back to the normalized name and then the ID for tasks and stations, and to unknown for objective descriptions. A dictionary that fails to load SHALL be reported as today and SHALL NOT reject the refresh.

#### Scenario: Translated objective

- **WHEN** an objective's description key has the English text "Locate the Emercom station on Ground Zero"
- **THEN** the catalog objective's description is that text

#### Scenario: Missing tasks dictionary

- **WHEN** the tasks dictionary download fails
- **THEN** the refresh succeeds, task names fall back to normalized names, objective descriptions are unknown, and the tasks dictionary is listed among the names that could not be loaded

### Requirement: Stored snapshots carry the task catalog optionally

A stored snapshot SHALL keep its task catalog and restore it unchanged on load. A snapshot stored without one, or whose stored task catalog cannot be read, SHALL load with its item data intact and its task catalog unavailable. The snapshot's schema version, authority and freshness rules SHALL NOT change.

#### Scenario: Restart restores the task catalog

- **WHEN** the app restarts with a cached snapshot that has a task catalog
- **THEN** the loaded snapshot's task catalog equals the stored one

#### Scenario: Snapshot cached before this change

- **WHEN** the app loads a snapshot stored without a task catalog
- **THEN** item data, prices and status behave as before and the task catalog reports unavailable until the next successful refresh

#### Scenario: Damaged stored task catalog

- **WHEN** a stored snapshot's task catalog has a field of the wrong type
- **THEN** the snapshot loads with its item data and an unavailable task catalog

### Requirement: The task catalog model is usable without Flutter or Windows

The task catalog model, its stored form and the parsing of the tarkov.dev task and hideout data SHALL be usable from a plain Dart program with no Flutter or Windows dependency. The rules and later non-desktop apps can then use them.

#### Scenario: Plain Dart test run

- **WHEN** the model's tests run under plain `dart test`
- **THEN** they pass without loading Flutter or any Windows library

#### Scenario: Flutter dependency introduced

- **WHEN** a change adds a Flutter or Windows-only dependency to the model
- **THEN** a dependency check fails the offline test suite

### Requirement: The task catalog does not change advice

Introducing the task catalog SHALL NOT change keep/sell advice, requirement rows or raid timers.

#### Scenario: Same advice with and without the block

- **WHEN** the same item data is loaded once with a task catalog and once without one
- **THEN** the advice, requirement rows and timer inputs are identical

#### Scenario: Task catalog unavailable

- **WHEN** the active snapshot has no task catalog
- **THEN** advice, requirement rows and timer inputs are the same as with one

### Requirement: Other task requirements are retained leniently

For each task the catalog SHALL keep its `otherRequirements` in source order: a `globalVariable` entry with its ID, variable ID, comparison and value; a `dialogue` entry with its ID and trader IDs; any other type with its ID, an unknown type and its raw type. An absent, malformed or wrong-typed list SHALL be kept as unknown, distinct from an empty list, and SHALL NOT reject the refresh. These references SHALL NOT be resolved.

#### Scenario: Global-variable requirement kept

- **WHEN** a task arrives with an other requirement of type `globalVariable`, variable `var-1`, comparison `>=` and value 5
- **THEN** the catalog task lists that requirement with variable `var-1`, comparison at-least and value 5

#### Scenario: Malformed other requirements

- **WHEN** a task arrives with `otherRequirements: "none"`, or with an entry that has no `type`
- **THEN** the catalog task reports its other requirements as unknown and the refresh succeeds

#### Scenario: Absent list

- **WHEN** a task arrives without `otherRequirements`
- **THEN** the catalog task reports its other requirements as unknown, while a task with `otherRequirements: []` reports none

### Requirement: Availability delays are retained leniently

For each task the catalog SHALL keep `availableDelaySecondsMin` and `availableDelaySecondsMax` as nonnegative whole seconds. An absent, negative or wrong-typed value SHALL be kept as unknown and SHALL NOT reject the refresh.

#### Scenario: Ten-hour delay

- **WHEN** a task arrives with both delay fields set to 36000
- **THEN** the catalog task reports a delay of 36000 to 36000 seconds

#### Scenario: Wrong-typed delay

- **WHEN** a task arrives with `availableDelaySecondsMin: "soon"` and no `availableDelaySecondsMax`
- **THEN** both delays are unknown and the refresh succeeds

### Requirement: Stored catalogs without the new facts still load

A stored task catalog written before other requirements and delays were kept SHALL load with both unknown on every task, without changing its stored format version. A stored catalog that has them SHALL restore them unchanged.

#### Scenario: Older stored catalog

- **WHEN** the app loads a snapshot whose stored task catalog has no other-requirement or delay fields
- **THEN** the task catalog is available, and every task reports its other requirements and delays as unknown

#### Scenario: Round trip

- **WHEN** a catalog with a dialogue requirement and a 1800-2100 second delay is stored and loaded
- **THEN** the loaded task has the same dialogue requirement and delay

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

### Requirement: Stored catalogs without traders still load
A stored task catalog written before traders were kept SHALL load with its traders unknown and every other fact unchanged. A stored catalog with traders SHALL restore them unchanged.

#### Scenario: Older stored catalog
- **WHEN** the app loads a snapshot whose stored task catalog has no traders
- **THEN** the task catalog is available, its tasks and stations are unchanged and its traders are unknown

#### Scenario: Round trip
- **WHEN** a catalog with Fence at levels 1 to 3 is stored and loaded
- **THEN** the loaded catalog has Fence at levels 1, 2, 3

### Requirement: Task item rewards retain phase and quantity

The catalog SHALL keep the start and finish item grants from the existing mode's tasks dataset, in source order within each phase, including repeated items. An absent or malformed list or unusable item ID SHALL make that phase unknown. A valid item ID with an absent or invalid quantity SHALL retain the item with unknown quantity. An empty list SHALL mean no item grants. These facts SHALL NOT cause another request or reject a refresh.

#### Scenario: Start and finish items from the existing dataset
- **WHEN** a task lists start and finish item grants, including repeat grants, alongside trader stock unlocks, and shares an objective ID with another task
- **THEN** each phase retains exactly its ordered item IDs and positive whole quantities, including the repeats, and no stock unlock is retained as an item grant

#### Scenario: Bad reward data stays local to its phase or quantity
- **WHEN** a task's start list is missing or malformed, or contains an unusable item ID, and its finish list contains a valid item ID with a missing or invalid quantity
- **THEN** the start grants are unknown, the finish item is kept with unknown quantity, and the task and catalog still load

#### Scenario: Empty item list is known
- **WHEN** a task lists an empty start item list and has no finish reward data
- **THEN** the start phase has no item grants and the finish phase is unknown

### Requirement: Stored catalogs retain item rewards compatibly

The existing stored catalog format SHALL restore start and finish item grants without changing their phase, order or quantity. A catalog stored without these fields SHALL load with both phases unknown and its existing task facts unchanged. The existing rule for damaged stored catalogs SHALL remain in force.

#### Scenario: Item grants survive a round trip
- **WHEN** a catalog with known and unknown reward quantities and repeated grants, including a rewarding task that shares an objective ID with another task, is stored and loaded
- **THEN** it restores the same items, phases, order and quantities

#### Scenario: Older catalog remains usable
- **WHEN** a version-one stored catalog has tasks without the new reward fields
- **THEN** the task catalog still loads with the same task IDs, prerequisites and flags, with both reward phases unknown

#### Scenario: Malformed stored reward field
- **WHEN** a version-one stored catalog has a task whose stored reward list has the wrong shape
- **THEN** restoring the progress catalog fails with a format error, as for any other malformed stored task field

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
