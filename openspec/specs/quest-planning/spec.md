# quest-planning Specification

## Purpose
Lets quest planners trace prerequisites across traders, find item rewards and count Kappa and Lightkeeper requirements from the catalog for one mode.

## Requirements

### Requirement: Trader views preserve prerequisite edges

The rules SHALL build a directed graph for one catalog mode. A trader view SHALL contain all quests assigned to that trader and every prerequisite edge into those quests, with the source's accepted statuses intact. A prerequisite from another trader SHALL be included as an external quest in the view. Catalog order SHALL govern local quests and their edges.

#### Scenario: Every edge in every frozen mode
- **WHEN** graphs are built from the frozen regular, PvE and seasonal catalogs
- **THEN** the trader views collectively contain exactly the source prerequisite rows, in their corresponding trader views, with the prerequisite and dependent IDs and accepted statuses unchanged
- **AND** every catalog quest appears as a local quest of its assigning trader, even when it has no prerequisites

#### Scenario: Cross-trader prerequisite
- **WHEN** a quest for trader B requires a quest for trader A while it is active
- **THEN** B's view includes A's quest as an external quest and the edge requiring it active
- **AND** A's view lists its quest as local and does not present B's quest as its own

#### Scenario: No quests for a trader
- **WHEN** a caller asks for the view of a trader with no quests in the catalog
- **THEN** the view has no quests, external quests or edges

#### Scenario: Quest has no assigned trader
- **WHEN** the catalog contains a quest with no known assigning trader
- **THEN** the quest is local to the unassigned view and does not disappear from the graph

### Requirement: Unlock paths list the full known chain

For a known target quest, the rules SHALL return every reachable prerequisite once, prerequisite before dependent, excluding the target itself. The path SHALL include cross-trader prerequisites and report which quests in the chain, including the target, have unknown prerequisite lists. Order SHALL be deterministic. The result SHALL NOT claim the target is available now.

#### Scenario: Full chain for every frozen target
- **WHEN** the rules trace each quest in the three frozen mode catalogs
- **THEN** each path contains exactly the ancestors reachable through the source's prerequisites, with no duplicates and every ancestor preceding its dependents on the path

#### Scenario: Unknown requirements in the chain
- **WHEN** target D requires B and C, both require A, and A's prerequisite list is unknown
- **THEN** A appears once before B and C, D is excluded and the path reports A's unchecked prerequisites

#### Scenario: Target requirements are unknown
- **WHEN** the target's prerequisite list is unknown
- **THEN** its path has no known prerequisite IDs and reports the target's unchecked prerequisites

#### Scenario: No prerequisites and unknown quest are distinct
- **WHEN** a caller traces a quest whose prerequisites are known empty and also traces an ID absent from the catalog
- **THEN** the first request returns an empty path with no unchecked quests, and the second returns no path

### Requirement: Direct unlock lookup retains statuses

The rules SHALL list every outgoing prerequisite edge for a quest, including edges to other traders, with the statuses accepted by the dependent quest. This lookup SHALL exclude indirect dependents. Its result SHALL describe dependencies, not certify that the quests are available now.

#### Scenario: Direct dependents across traders
- **WHEN** B and C require A, C belongs to a different trader and accepts A failed only, and D requires only B
- **THEN** A's direct lookup returns edges for B and C, with failed preserved for C, and does not return D

#### Scenario: No dependents
- **WHEN** a caller asks what a leaf quest or an unknown quest ID unlocks
- **THEN** the lookup returns no edges

### Requirement: Invalid graphs fail only in planning

Each frozen mode's graph SHALL be acyclic. Graph construction SHALL reject cycles, duplicate quest IDs and unresolved prerequisite IDs without removing edges or returning a partial graph. A graph failure SHALL leave catalog parsing, item reward lookup and flag counting independent of the failed graph.

#### Scenario: Every frozen mode is acyclic
- **WHEN** the offline suite independently checks the complete prerequisite sets in the regular, PvE and seasonal fixtures
- **THEN** all source quests can be topologically ordered without leaving a cycle

#### Scenario: Cycle does not discard other catalog facts
- **WHEN** a catalog contains a prerequisite cycle
- **THEN** the graph build reports an error instead of exposing a graph, while reward lookup and flag counts can still use the catalog

#### Scenario: Invalid graph identities
- **WHEN** a caller builds a graph from a catalog with a duplicate quest ID or an unresolved prerequisite ID
- **THEN** the graph build reports the invalid ID instead of exposing a graph

### Requirement: Item lookup finds all rewarding quests

The rules SHALL return each quest that grants an item ID at start or finish, in catalog order and within the supplied mode. Each quest SHALL appear once for an item even if the grant repeats. Trader stock unlocks and non-item rewards SHALL NOT contribute. An absent item ID SHALL yield no results.

#### Scenario: Every item lookup matches the frozen source
- **WHEN** the rules index each frozen mode catalog
- **THEN** searching each item ID in either source reward phase returns exactly the quests granting that item in that mode, with no duplicates

#### Scenario: Unknown phase or repeated item
- **WHEN** one quest has an unknown start phase and two finish grants of an item, and another grants the item at both start and finish
- **THEN** searching the item returns each of the two quests once, and searching an unrecognized item returns no quests

### Requirement: Unknown goal flags count as unchecked

For Kappa and Lightkeeper independently, the rules SHALL count each catalog quest with a true flag as required, a false flag as not required and an unknown flag as unchecked. The counts SHALL depend only on the supplied mode's catalog, not on the player's quest states.

#### Scenario: Frozen counts match both flags
- **WHEN** the rules count flags in each frozen mode catalog
- **THEN** Kappa and Lightkeeper counts each equal the corresponding source flag counts for that mode

#### Scenario: Unchecked is not false
- **WHEN** a quest has an unknown Kappa flag and a true Lightkeeper flag
- **THEN** it counts as unchecked for Kappa and required for Lightkeeper

### Requirement: Frozen quest proofs cover every supported mode

Offline tests SHALL use a committed projection of every task in regular, PvE and seasonal mode, with source URLs, capture date and hashes recorded. The projection SHALL keep the source IDs, prerequisite rows, item grants and goal flags unchanged. Tests SHALL NOT fetch data or launch the app.

#### Scenario: Complete source projection
- **WHEN** the offline suite loads the frozen projections
- **THEN** the three modes have the recorded source task counts, and each committed projection matches its recorded hash

#### Scenario: Fixture changed without a new capture
- **WHEN** a projected fixture's contents no longer match its recorded hash
- **THEN** the offline suite rejects that fixture
