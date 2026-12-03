# Runtime map data delta

## MODIFIED Requirements

### Requirement: Last-good data and honest fallback

For the selected mode, the system SHALL use its validated last-good snapshot regardless of age, including after a failed refresh. Without one, it SHALL use the regular-mode marker inventory from the active map's prepared metadata and identify it as a regular-mode fallback, not as selected-mode live data. Artwork installation and marker refresh SHALL be independent. Cached marker data SHALL NOT hide a failure to load artwork for the selected map.

#### Scenario: Old cache and failure
- **WHEN** a mode snapshot was checked long ago and a new refresh fails
- **THEN** that snapshot remains available with its source, last check and current failure visible, without age-based expiry

#### Scenario: Cache unavailable
- **WHEN** no usable snapshot exists for PvE, including when artwork is file-backed
- **THEN** the app displays the prepared regular-mode markers as a labelled fallback while preserving the selected PvE mode

#### Scenario: Broken bundle
- **WHEN** neither a valid local generation nor the bundled artwork can load for the selected map even though cached marker metadata exists
- **THEN** the map reports the artwork load failure instead of masking it with cached metadata

#### Scenario: Map artwork is installed without a marker refresh
- **WHEN** a downloaded map passes verification and the selected mode already has usable marker data for that map's calibration
- **THEN** the app keeps using that mode's marker data without making a marker refresh request merely because artwork was installed
