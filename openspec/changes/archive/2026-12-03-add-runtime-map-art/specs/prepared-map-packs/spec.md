# Prepared map packs delta

## MODIFIED Requirements

### Requirement: Only the active generation is ever used

For each map, the app SHALL prefer a verified current local generation, then the active bundled artwork, then the latest verified older local generation in a supported format. A local generation is current only if its map record and verified output inventory match the running release, using the release's authorized exact or canonical PNG hashes as applicable. The app SHALL identify an older map in use and offer its replacement through Settings. It SHALL not read staging or another bundled version. The committed pack retains preparation version 5, its complete map set, and rejection of other versions by the app and candidate validator. A repository rollback still restores the generation and matching code from git history.

#### Scenario: Active generation loads
- **WHEN** no local generation has been installed and `assets/maps/active.json` names a valid preparation version 5 generation
- **THEN** the app loads the bundled generation without requiring a download, and reads no other bundled generation

#### Scenario: Local artwork is installed for some maps
- **WHEN** the local store has a valid current generation for Woods but not for Customs
- **THEN** Woods reads its file-backed artwork, and Customs uses only the artwork from the active bundled generation

#### Scenario: A local map installed from canonical PNGs is current
- **WHEN** a local map matches the running release and its receipt identifies verified canonical PNGs where the release allows them
- **THEN** the app uses it as current; a receipt claiming a representation that does not match the verified inputs does not make the map current

#### Scenario: The newest local artwork is unusable
- **WHEN** the newest published local generation fails verification
- **THEN** the app reports the failure and uses its next usable source in order, never reading staged artwork

#### Scenario: An older installed map does not replace newer bundled artwork
- **WHEN** the running release's map record or output hashes differ from the installed Woods generation and the current bundle includes Woods
- **THEN** Woods uses the bundled artwork and Settings offers to install the current version

#### Scenario: An older installed map remains available without bundled artwork
- **WHEN** the running release's map record or output hashes differ from the installed Woods generation and the current bundle has no Woods artwork
- **THEN** the verified older Woods map remains usable, the app identifies it as an earlier version, and the next explicit install attempts the current one

#### Scenario: Active generation is broken
- **WHEN** a map has no usable local generation and the active bundled generation cannot be loaded
- **THEN** the map area shows the load error and the app reads no other bundled generation

#### Scenario: Older preparation version
- **WHEN** the bundled manifest declares preparation version 4
- **THEN** the app refuses it with an error naming preparation version 4, and candidate validation refuses it as an unsupported preparation version
