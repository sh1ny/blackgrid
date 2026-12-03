# Runtime map artwork delta

## MODIFIED Requirements

### Requirement: Local artwork preparation reproduces the reviewed pack

Local installation SHALL prepare one map at a time away from the UI with the shared normalizer and compiler. It SHALL verify the reviewed scene, exact output paths and exact hashes before publishing. Only tiles and witnesses made from admitted canonical PNGs SHALL use canonical hashes. All 13 maps, including Labs, Icebreaker and Labyrinth, SHALL use this path.

#### Scenario: Release-mode reproduction
- **WHEN** the production preparation path runs in a release-mode executable with the verified cache for all supported maps and network requests are refused
- **THEN** all 13 maps reproduce the exact reviewed paths and hashes for the representations supplied; vectors and their intermediates are byte-exact, and only outputs corresponding to canonical inputs match canonical rather than original file hashes

#### Scenario: Release-mode reproduction from re-encoded PNGs
- **WHEN** release-mode installation receives independently re-encoded fixtures in place of selected verified drawn and transparent PNGs
- **THEN** only those tile or witness outputs use their pinned canonical file hashes, the scene and complete output paths still match, and all other output hashes are unchanged

#### Scenario: Hosted qualification cache is missing or damaged
- **WHEN** release-mode qualification on hosted CI cannot read a complete cache of authorized source representations
- **THEN** the qualification fails naming the missing or invalid input, without skipping the test or fetching sources

#### Scenario: Preparation is incomplete or differs
- **WHEN** preparation fails or its scene, output paths, vector format or hashes differ from the expected result
- **THEN** the candidate is not published and installation reports a preparation failure

## ADDED Requirements

### Requirement: Map artwork availability is visible without bundled art

A map with no usable local artwork SHALL distinguish pending local verification, not yet downloaded and failed artwork. The Map area SHALL link to Maps in Settings. A metadata-load failure remains a separate error. Existing verified artwork SHALL remain usable while an update is attempted.

#### Scenario: Clean profile before download
- **WHEN** the app opens with a valid pack and no local artwork
- **THEN** it offers first-run consent without starting an artwork request, and the Map area identifies the selected map as unavailable until downloaded and offers Maps in Settings

#### Scenario: Saved artwork is being verified
- **WHEN** the local artwork for the selected map is still being verified
- **THEN** the Map area shows that work as pending instead of reporting a failed asset load

#### Scenario: Missing map fails to install
- **WHEN** an attempted install fails for a map that has no usable local artwork
- **THEN** the map remains unavailable, Settings reports the failure and offers a retry, and the app does not open bundled artwork
