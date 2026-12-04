## MODIFIED Requirements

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
