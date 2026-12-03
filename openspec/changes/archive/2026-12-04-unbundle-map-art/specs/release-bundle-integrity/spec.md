# Release bundle integrity delta

## ADDED Requirements

### Requirement: Releases carry the artwork download plan, not map artwork

`bundle:check` SHALL require the reviewed download plan in a Release bundle and fail if it contains map source or prepared artwork, including SVGs, compiler intermediates, compiled vectors, raster tiles or witnesses. It SHALL admit the required map control files and continue checking project-authored icons and separately noticed OCR assets under their existing rules.

#### Scenario: Art-free release bundle
- **WHEN** a Release bundle contains the exact required map download data and no artwork
- **THEN** the map artwork step passes without any network request

#### Scenario: Map artwork is packaged
- **WHEN** a map artwork file is present anywhere in the Release bundle, including stale files in an inactive generation or a copied source elsewhere
- **THEN** the gate exits non-zero and names the file

#### Scenario: Required download data is absent or mismatched
- **WHEN** a required carried control file is absent or mismatched: the pointer, manifest, attribution notice, frozen terms, source index, PNG pins, calibration, interactive metadata or one of the six frozen marker data files
- **THEN** the gate exits non-zero and names the missing or mismatched file
