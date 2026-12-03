# Runtime map data delta

## MODIFIED Requirements

### Requirement: Last-good data and honest fallback
For the selected mode, the system SHALL use its validated last-good snapshot regardless of age, including after a failed refresh. Without one it SHALL use the regular-mode inventory from prepared metadata and label it as a fallback. Artwork installation and marker refresh SHALL be independent. Cached marker data SHALL NOT make unavailable artwork appear available.

#### Scenario: Old cache and failure
- **WHEN** a mode snapshot was checked long ago and a new refresh fails
- **THEN** that snapshot remains available with its source, last check and current failure visible, without age-based expiry

#### Scenario: Cache unavailable
- **WHEN** no usable snapshot exists for PvE and the selected map has verified local artwork
- **THEN** the app displays the prepared regular-mode markers as a labelled fallback while preserving the selected PvE mode

#### Scenario: Artwork unavailable
- **WHEN** no valid local generation can be loaded for the selected map even though cached marker metadata exists
- **THEN** the map reports the artwork as unavailable rather than showing the cached metadata as an available map

#### Scenario: Broken bundle
- **WHEN** the bundled metadata pack fails to load even though a mode marker snapshot was previously cached
- **THEN** the map reports the metadata load error instead of masking it with cached markers

#### Scenario: Map artwork is installed without a marker refresh
- **WHEN** a downloaded map passes verification and the selected mode already has usable marker data for that map's calibration
- **THEN** the app keeps using that mode's marker data without making a marker refresh request merely because artwork was installed
