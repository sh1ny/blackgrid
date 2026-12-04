# runtime-map-data Specification

## Purpose
Provide mode-specific, refreshable marker facts over the existing prepared artwork, with durable last-good data and a truthful offline fallback.

## Requirements

### Requirement: Mode-specific complete snapshots
The system SHALL acquire maps, tasks and traders and their English dictionaries for the effective regular, PvE or seasonal PvP mode as one candidate. It SHALL validate parser-required JSON roots, keys, types and needed records before accepting the whole candidate. A malformed needed record SHALL fail the candidate rather than be silently discarded.

#### Scenario: Complete structurally valid candidate
- **WHEN** all six sources provide the required roots and well-formed consumed records
- **THEN** the system can normalize the complete candidate for the selected mode

#### Scenario: Required input is malformed
- **WHEN** a required root or key is missing or a consumed record has a malformed type or position
- **THEN** the candidate fails with a source-specific error and no partial snapshot is published

### Requirement: Upstream content can evolve
The system SHALL accept valid additions, removals, empty collections and changes to maps, quests, names, coordinates and boss chances without comparison to historical content, marker counts, identities, placements or hashes. Existing marker categories, label rules and source-position multiplicity SHALL apply.

#### Scenario: Valid changed content
- **WHEN** a complete structurally valid snapshot removes a quest and a supported source map, adds an unsupported map and changes a boss position or chance
- **THEN** it is accepted, the removed quest is absent, the removed map has an empty marker inventory over its still-selectable prepared artwork, and the unsupported map does not become selectable

#### Scenario: Empty is not malformed
- **WHEN** a required collection is present with the correct type but empty
- **THEN** its empty content is accepted without inventing markers

#### Scenario: Removed reference or translation
- **WHEN** valid collections or dictionaries omit a previously referenced quest, trader, item or translation ID
- **THEN** the candidate is accepted without a historical referential-completeness gate, unavailable names or optional facts are omitted or reported unavailable under existing presentation rules, and no facts are invented

### Requirement: Conditional acquisition and atomic persistence
Each mode SHALL retain a validated last-good snapshot with the six exact source bodies and per-source validators. Refresh SHALL prefer ETag, then Last-Modified, otherwise an unconditional request. A 304 SHALL reuse only the exact usable cached body for that source; without it, refresh SHALL fail without retry. Bodies and validators SHALL become durable together, and their markers active, only after the complete candidate normalizes and is stored.

#### Scenario: Mixed revalidation
- **WHEN** some sources return 304 with usable cached bodies and others return new valid bodies
- **THEN** one candidate is normalized from those exact six bodies and committed atomically

#### Scenario: Partial failure
- **WHEN** any source fails, exceeds a limit, redirects, returns unusable 304, fails structural validation or storage fails
- **THEN** no partial candidate or validator replaces the last-good snapshot, and the failure is reported

### Requirement: Acquisition is resource bounded
Acquisition SHALL reject redirects and bound each request to 30 seconds and 16 MiB and the whole refresh to 120 seconds and 64 MiB. There SHALL be no automatic retries.

#### Scenario: Acquisition within limits
- **WHEN** all six requests complete within their limits without redirects and provide usable bodies
- **THEN** acquisition passes those bodies to candidate validation

#### Scenario: Acquisition limit is exceeded
- **WHEN** a source exceeds a byte or time limit or redirects
- **THEN** acquisition fails, preserves the last-good snapshot and reports the failure without an automatic retry

### Requirement: Runtime facts remain complete and local
Runtime markers SHALL be derived from the six source bodies by the shared normalizer, with complete logical facts, optional absence and business identities, and local reads without network detail requests. Markers that share a task, objective or location SHALL share its frozen facts rather than copy them. The shared parser and frozen offline bytes SHALL remain unchanged. Quest tracking is outside this change.

#### Scenario: Shared facts remain local and complete
- **WHEN** many markers refer to the same task, objective or location with nested facts
- **THEN** each marker exposes the complete source and derived facts, preserving optional-field absence, logical marker/source identities and quest/objective/item relationships, and popup, search, filters and identity reads resolve them locally without network requests

#### Scenario: Complete frozen runtime qualification
- **WHEN** the active pack's complete carried six-source closure is normalized through the runtime pipeline
- **THEN** it yields the bundled marker inventory, while the offline pack still reproduces byte-identically

### Requirement: Last-good data and honest fallback
For the selected mode, the system SHALL use its validated last-good snapshot regardless of age, including after a failed refresh. Without one it SHALL use the regular-mode inventory from prepared metadata and label it as a fallback. With usable prepared metadata and a known mode, the system SHALL load the marker cache and allow automatic and manual marker refresh independently of artwork. Cached marker data SHALL NOT make unavailable artwork appear available.

#### Scenario: Old cache and failure
- **WHEN** a mode snapshot was checked long ago and a new refresh fails
- **THEN** that snapshot remains available with its source, last check and current failure visible, without age-based expiry

#### Scenario: Cache unavailable
- **WHEN** no usable snapshot exists for PvE and the selected map has verified local artwork
- **THEN** the app displays the prepared regular-mode markers as a labelled fallback while preserving the selected PvE mode

#### Scenario: First run without artwork or cache
- **WHEN** a known mode is selected, prepared metadata loads, and the profile has neither local artwork nor a marker snapshot
- **THEN** regular-mode markers are the fallback until data is refreshed, the automatic refresh runs, and a manual refresh can run without installing artwork

#### Scenario: Artwork unavailable
- **WHEN** prepared metadata loads and a selected mode has a valid cached marker snapshot, but no verified local artwork is available for the selected map
- **THEN** the app loads the cached markers for that mode but reports the map artwork as unavailable

#### Scenario: Broken bundle
- **WHEN** the bundled metadata pack fails to load even though a mode marker snapshot was previously cached
- **THEN** the map reports the metadata load error instead of masking it with cached markers

#### Scenario: Map artwork is installed without a marker refresh
- **WHEN** the selected map’s verified artwork becomes available and the selected mode already has usable marker data for that map’s calibration
- **THEN** the map uses that mode’s markers without restarting, changing modes, or making a marker refresh request merely because artwork was installed

### Requirement: Cached data is re-derived on load
The cache SHALL store only the six source bodies, their validators and the check time per mode. Markers SHALL be re-derived from those bodies by the current normalizer and active pack whenever the cache is loaded, so a cache never carries a stale normalized form. An incomplete or unparsable cache SHALL NOT be used.

#### Scenario: Usable cache
- **WHEN** a complete cache for the selected mode normalizes successfully against the active pack
- **THEN** it is available as the selected mode's last-good snapshot regardless of age

#### Scenario: Unusable cache
- **WHEN** the stored sources are incomplete or fail normalization
- **THEN** that cache is not displayed, the labelled bundled fallback stays, the failure is reported and a refresh still runs

### Requirement: Refresh scheduling and status are separate
The system SHALL start refresh in the background at startup and when the effective mode changes, without blocking startup or navigation, and SHALL provide a separate Settings action to refresh map data. Settings SHALL expose the selected mode, actual source, last check and refresh failure independently of item-data status. No polling, automatic retry or new refresh toggle SHALL be introduced.

#### Scenario: Independent map refresh status
- **WHEN** startup begins or the effective mode changes and map-data refresh is pending or fails
- **THEN** navigation remains usable and Settings shows map-data mode, actual source, last check and failure independently of item-data status

#### Scenario: Manual refresh
- **WHEN** the player invokes Refresh map data in Settings
- **THEN** the selected mode is refreshed without initiating an item-data refresh

### Requirement: Concurrent refreshes preserve selected-mode authority
Same-mode concurrent triggers SHALL join one operation. An obsolete mode result SHALL NOT replace the selected mode's display.

#### Scenario: Mode changes during refresh
- **WHEN** the selected mode changes while a previous mode's refresh is in flight
- **THEN** only the new mode's usable cache or labelled fallback is displayed and a late prior-mode completion cannot replace it

#### Scenario: Manual refresh joins startup
- **WHEN** the player requests map refresh while that mode's automatic refresh is in flight
- **THEN** the existing operation is joined and map status reports its outcome

### Requirement: Coherent marker activation
On successful complete publication the map SHALL immediately use one coherent marker generation for rendering, browsing, filtering, hit testing, accessibility and summaries. It SHALL preserve selected map, view, floor, pins and user filters; content replacement SHALL clear marker selection, its bubble and linked highlights. Artwork, geometry, calibration and location labels remain pack-owned.

#### Scenario: Active map changes
- **WHEN** a new marker snapshot is published while the player has navigated and selected a marker
- **THEN** all marker consumers see the new generation, the marker selection clears, and navigation, floor, pins and filter preferences remain unchanged

#### Scenario: Unchanged content is checked
- **WHEN** a successful refresh confirms the same marker content
- **THEN** its check status updates without unnecessarily clearing the marker selection

### Requirement: Historical floor overrides are conditional
Historical floor overrides SHALL apply only to existing markers whose identity and placement assumptions still match; otherwise they SHALL be omitted and the existing floor policy used, without blocking publication or restoring removed markers.

#### Scenario: Reviewed floor assumptions still match
- **WHEN** a present marker retains its reviewed identity and placement assumptions
- **THEN** its applicable historical floor override remains attached

#### Scenario: Stale floor override
- **WHEN** a historically overridden marker is removed or its identity or assumed placement changes
- **THEN** it is not resurrected or forced to its old floor, and the valid snapshot remains acceptable
