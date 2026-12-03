# prepared-map-packs Specification

## Purpose
Defines how Blackgrid's offline-prepared map packs are built, proven and accepted. Each pack records the toolchain that built it and binds every compiled vector to its source by reproduction, not by pinned versions. The committed pack can be checked and rebuilt with one command whenever the preparation libraries change, and the app accepts any pack whose vector format it can decode.

## Requirements

### Requirement: A pack records the toolchain that built it

A pack build SHALL record in its manifest the resolved versions of `xml`, `image`, `vector_graphics_compiler`, `vector_graphics` and `vector_graphics_codec`, as resolved for the project when the build runs. A recorded version SHALL NOT be written from a fixed value in the tool. No validation or load SHALL require a recorded version to equal any particular value.

#### Scenario: Build records the installed versions
- **WHEN** a pack is built while the project resolves `vector_graphics_compiler` 1.3.4 and `image` 4.13.1
- **THEN** the manifest's toolchain record lists `vector_graphics_compiler` 1.3.4 and `image` 4.13.1, plus the resolved versions of the other three packages

#### Scenario: A package is not resolved
- **WHEN** a pack build starts and the project's resolved packages do not include `vector_graphics_codec`
- **THEN** the build fails before writing a candidate, with an error that names `vector_graphics_codec`

#### Scenario: An older recorded version still validates
- **WHEN** a pack whose `toolchain` record lists `vector_graphics_compiler` 1.3.0 and which records vector format 1 is validated with compiler 1.3.4 installed, and every vector recompiles to the committed bytes
- **THEN** validation passes

#### Scenario: Separate compile step records the compiling toolchain
- **WHEN** a candidate is normalized while the project resolves compiler 1.3.0, the project is then resolved to compiler 1.3.4, and the separate compile step runs
- **THEN** the compiled candidate's `toolchain` record lists compiler 1.3.4

### Requirement: Compiled vectors are deterministic

A pack build SHALL compile each vector component twice from the same compiler input. It SHALL fail if the two outputs differ in any byte, naming the component. A failed build SHALL leave no promotable candidate.

#### Scenario: Stable compiler
- **WHEN** a build compiles a component and both compilations give the same bytes
- **THEN** that payload is written and the build continues

#### Scenario: Unstable compiler output
- **WHEN** the two compilations of `artwork/customs/Ground_Level.vec` differ
- **THEN** the build fails with an error naming `artwork/customs/Ground_Level.vec`, and the candidate has no manifest, so it cannot be validated or promoted

### Requirement: Every compiled vector is bound to its source by recompilation

Validation SHALL recompile each vector component's compiler input, which is derived from the source SVG the pack carries as evidence, with the installed compiler. It SHALL reject the pack unless the committed payload is byte-identical to that output. No hash table of expected payloads SHALL be kept in the tool.

#### Scenario: Unmodified pack
- **WHEN** a pack built with the installed compiler is validated
- **THEN** validation passes

#### Scenario: Substituted payload
- **WHEN** another component's valid `.vec` is copied over `artwork/interchange/Ground_Level.vec` and the manifest's output hashes are updated to match
- **THEN** validation fails with an error naming `artwork/interchange/Ground_Level.vec`

### Requirement: A pack records and is checked against its vector format

Whichever step compiles the vectors SHALL record in the manifest the vector codec format number written in the header of the compiled payloads. Validation of a compiled pack SHALL reject a missing record, and any payload whose header does not carry the vector magic number and the recorded format. It SHALL check headers before comparing payload bytes. An uncompiled candidate carries no format record.

#### Scenario: Consistent format
- **WHEN** every compiled payload's header carries format 1 and the manifest records format 1
- **THEN** validation passes this check

#### Scenario: Mismatched payload header
- **WHEN** the manifest records format 1, one payload's header carries format 2, and the manifest's output hash for that payload is updated to match
- **THEN** validation fails with an error naming that payload and both formats

#### Scenario: Missing format record
- **WHEN** a compiled pack's manifest has no vector format record
- **THEN** validation fails with an error saying the vector format is not recorded

#### Scenario: Uncompiled candidate
- **WHEN** a normalized, uncompiled candidate with no format record is validated as uncompiled
- **THEN** validation passes, and promoting it fails because its vectors are not compiled

### Requirement: The app accepts packs in the vector format it decodes

The app SHALL load a pack whose manifest says its vectors are compiled and records the vector format that the app's bundled vector runtime decodes, whatever toolchain versions the manifest records. It SHALL refuse any other pack with an error that names the recorded format and the supported format. The map area SHALL show that error as a load failure.

#### Scenario: Supported format with other recorded versions
- **WHEN** the active manifest records format 1, the app decodes format 1, and the toolchain record lists compiler 9.9.9
- **THEN** the pack loads

#### Scenario: Unsupported format
- **WHEN** the active manifest records format 2 and the app decodes format 1
- **THEN** loading fails with a message naming format 2 and format 1, and the map area shows the load failure

#### Scenario: No format record
- **WHEN** the active manifest has no vector format record
- **THEN** loading fails with a message saying the vector format is not recorded

### Requirement: The app's supported vector format matches its vector runtime

The project SHALL keep the app's supported vector format equal to the format that the resolved `vector_graphics_codec` writes and decodes. A dependency update that changes the codec's format SHALL fail the fast test suite until the supported format and the pack are updated together.

#### Scenario: Codec unchanged
- **WHEN** the fast test suite encodes a small SVG with the resolved compiler and reads the header format
- **THEN** it equals the app's supported format, and the resolved runtime decodes the payload without error

#### Scenario: Codec format changes
- **WHEN** a dependency update resolves a codec that writes format 2 while the app supports format 1
- **THEN** the fast test suite fails with a message naming both formats and `mise run maps:rebuild`

### Requirement: The committed pack is checked for reproducibility

A check SHALL first verify that the active generation's id is the hash of its manifest and that its files are exactly the manifest's outputs. It SHALL then rebuild the generation offline from its own files with the installed toolchain and compare, ignoring only the toolchain record. It SHALL pass only when everything else is byte-identical. It SHALL run in CI and SHALL NOT modify the repository.

#### Scenario: Toolchain update with identical output
- **WHEN** the compiler moves to a new version that compiles every component to the committed bytes, and the check runs
- **THEN** the check passes and prints `Map pack <generation id> reproduced byte-identically with` followed by the five resolved package versions it used, and the repository is unchanged

#### Scenario: Toolchain update that changes output
- **WHEN** a new compiler version changes the bytes of `artwork/woods/Ground_Level.vec` and the check runs
- **THEN** the check fails, prints the per-map change summary as `woods Ground_Level: 1 changed file(s)`, lists `artwork/woods/Ground_Level.vec`, names `mise run maps:rebuild`, and leaves the repository and `assets/maps/active.json` unchanged

#### Scenario: A needed input is not carried
- **WHEN** the rebuild needs a source file that the committed generation does not carry
- **THEN** the check fails with an error naming that source path, without network access

#### Scenario: Committed evidence was edited
- **WHEN** a committed evidence file no longer matches the hash in the generation's source index
- **THEN** the check fails with an error naming that file

#### Scenario: Committed output was edited
- **WHEN** `artwork/customs/Ground_Level.svg` in the active generation is edited in place, or an extra file is added to the generation's folder
- **THEN** the check fails before rebuilding, with an error naming that file

#### Scenario: Manifest no longer matches its generation id
- **WHEN** the active generation's `manifest.json` is rewritten in place, so its hash differs from the generation id in `assets/maps/active.json`
- **THEN** the check fails before rebuilding, with an error naming the generation id

### Requirement: One command rebuilds and promotes the committed pack

A rebuild command SHALL refuse interrupted-promotion leftovers, verify the committed generation and asset markers, and rebuild offline. Only a validated result SHALL be promoted, after which it SHALL update the asset declarations and delete every other generation. It SHALL report changed files and manifest values per map and floor, and SHALL require the owner's check when anything but the toolchain record changed.

#### Scenario: Only provenance changes
- **WHEN** the rebuilt manifest is identical to the active generation's apart from the toolchain record
- **THEN** a new generation is promoted, `assets/maps/active.json` names it, the map asset declarations list its directories, the previous generation folder is deleted, and the report says nothing but provenance changed and does not ask for the owner's check

#### Scenario: Manifest values change without a file change
- **WHEN** the rebuild changes the display crop of `thelab` and no output file
- **THEN** the new generation is promoted, the report prints `thelab: manifest values changed`, and it says the owner must check the maps listed in the app before merge

#### Scenario: Artwork bytes change
- **WHEN** the rebuild changes `artwork/woods/Ground_Level.vec` and two tiles of `thelab` `First_Level`
- **THEN** the new generation is promoted, and the report prints `woods Ground_Level: 1 changed file(s)` and `thelab First_Level: 2 changed file(s)`, lists those paths, and says the owner must check those maps in the app before merge

#### Scenario: Validation fails
- **WHEN** the rebuilt candidate fails validation
- **THEN** nothing is promoted or deleted, the active generation and `assets/maps/active.json` and the map asset declarations are unchanged, the command exits non-zero with the validation error, and the candidate folder is kept and named for inspection

#### Scenario: Asset declaration markers missing
- **WHEN** `pubspec.yaml` lacks the begin or end marker of the generated map asset block, or has either twice
- **THEN** the command fails before rebuilding, with an error naming the marker, and nothing under `assets/maps/` changes

#### Scenario: Interrupted earlier promotion
- **WHEN** `assets/maps/active.next.json` or a `versions/.<id>.staging` folder for any id is left from an interrupted promotion
- **THEN** the command fails before rebuilding, names the leftover path, and nothing under `assets/maps/` changes, the leftover included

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

### Requirement: Refreshed marker metadata is a complete frozen source generation
A metadata refresh SHALL derive supported artwork maps' markers from a fresh regular-mode REST map, task and trader snapshot with its English dictionaries. It SHALL carry the exact acquired bytes, source URLs and hashes in a new generation. Required parser roots, keys and needed record shapes SHALL be validated; malformed required records and ambiguous source identities SHALL fail without changing the active generation. A supported artwork map absent from a structurally valid source SHALL have an empty marker inventory; new unsupported source maps SHALL NOT become selectable or block metadata renewal. Existing marker categories and label rules SHALL remain in force. Historical content, counts, identities, placements and hashes SHALL NOT be admission gates for new source content.

#### Scenario: Refresh covers the supported inventory
- **WHEN** a refreshed snapshot contains supported map identities and the required marker, task, trader and English dictionaries
- **THEN** the candidate retains the complete supported artwork map set and its prepared marker inventory is derived from those recorded sources, including non-boss markers

#### Scenario: Source identity is missing or ambiguous
- **WHEN** a supported source map is absent or appears twice under the same source identity in the refreshed snapshot
- **THEN** absence yields an empty inventory for that prepared map, while ambiguity fails validation naming that identity and leaves the active generation unchanged

#### Scenario: Required metadata is malformed
- **WHEN** a required source dictionary or a position-bearing record has an invalid structure
- **THEN** preparation or validation fails with the offending source identified rather than silently dropping that record, and the active generation is unchanged

#### Scenario: Acquired evidence is altered
- **WHEN** carried metadata bytes no longer match their recorded source hash
- **THEN** validation fails naming the source and the candidate cannot be promoted

#### Scenario: Renewal tolerates unused uncarried indexed sources
- **WHEN** a verified baseline generation indexes an unused source whose bytes it does not carry, and a metadata renewal replaces the six permitted metadata inputs
- **THEN** renewal can rebuild and validate from the generation-backed build-read closure without acquiring that unused source, while retaining the exact source index inventory and unchanged non-metadata records; a missing input needed by the build or replacement bytes changed after staging still fails validation and prevents promotion

#### Scenario: Upstream content evolves
- **WHEN** valid new metadata removes quests or markers, adds markers, changes names, positions or boss chances, or supplies empty collections
- **THEN** renewal derives those facts from the new frozen sources without requiring equality with the baseline

#### Scenario: Optional references and translations disappear
- **WHEN** a structurally valid source has empty map or task collections or a dictionary no longer includes a previously referenced quest, trader, item or translation ID
- **THEN** renewal accepts that content without requiring historical referential completeness, derives available facts without invention, and applies existing unavailable-name or omission behavior

### Requirement: Boss position coverage is preserved per source map
Each source boss location position SHALL produce exactly one boss marker in its supported source map, preserving mob identity, resolved name, location, coordinates and boss-wide spawn chance under the existing label rules. Validation SHALL reject missing, extra, misassigned or altered records relative to the candidate's own frozen source, not relative to historical source content. Multiplicity SHALL be preserved. Explicitly empty location or position lists SHALL produce no invented position markers.

#### Scenario: Boss records retain their source facts
- **WHEN** a frozen boss record has positions on a supported map and its boss-wide chance differs from its location chance
- **THEN** every position appears in that map with the source mob, resolved name, location and coordinates, and uses the boss-wide chance rather than the location chance

#### Scenario: Same-count corruption is rejected
- **WHEN** a candidate loses a boss position, adds one, moves one to another map, or changes its mob, name, location, coordinates or spawn chance relative to its own frozen source, including changes that preserve the total marker count
- **THEN** validation fails identifying the affected map or record and the candidate cannot be promoted

#### Scenario: Repeated boss positions retain multiplicity
- **WHEN** source records repeat a mob and position, including records with different spawn chances
- **THEN** the prepared map retains every occurrence with its own associated facts instead of deduplicating them

#### Scenario: Source supplies no boss coordinates
- **WHEN** a boss has an explicitly empty location list or a location has an explicitly empty position list
- **THEN** no position marker is invented for it, validation accepts that empty coverage, and the refresh evidence identifies the empty source coverage rather than claiming it as a mapped location

### Requirement: Metadata-only refresh preserves prepared artwork and calibration
A metadata-only refresh SHALL preserve the baseline's artwork bytes, notices, calibration, map geometry, artwork frames, display crops, floor inventory, place labels and rendering metadata. Historical marker floor overrides SHALL be applied only while their marker identity and placement assumptions match; otherwise the existing floor policy SHALL apply without blocking renewal or inventing a removed marker. A non-metadata preservation failure SHALL prevent promotion. Metadata changes SHALL retain the existing per-map report and owner-check requirement.

#### Scenario: Metadata changes without artwork changes
- **WHEN** refreshed marker data changes map records but every preserved artwork and calibration property matches the active baseline
- **THEN** the new generation carries those unchanged properties, the report names the changed maps, and the owner check remains required before merge

#### Scenario: Artwork or calibration drifts
- **WHEN** a candidate changes any preserved artwork byte, notice, frame, crop, geometry, floor inventory, place label or rendering metadata
- **THEN** metadata-only validation fails naming the changed property and the active generation, pointer and asset declarations remain unchanged

#### Scenario: Reviewed floor ownership no longer matches
- **WHEN** a refreshed source removes a reviewed floor-assigned marker or changes its identity or reviewed placement assumptions
- **THEN** renewal does not restore the marker or force the stale assignment, and uses the existing floor policy for any remaining marker without changing calibration or rejecting valid content

### Requirement: Fresh artwork is staged independently of publication

An explicit refresh operation SHALL acquire fresh artwork, required interactive source metadata and terms for the supported inventory, construct a frozen candidate, validate it and report changes by map and floor. It SHALL retain byte-for-byte the verified baseline's six regular-mode marker, task and trader sources and their English dictionaries, and retain its calibration by default. It SHALL leave the active generation, pointer and asset declarations unchanged.

#### Scenario: Changed artwork stages without publication
- **WHEN** admitted artwork differs and the complete candidate validates
- **THEN** the operation stages the candidate, reports changed maps, floors, files and manifest values, and leaves active assets, pointer and declarations unchanged

#### Scenario: No artwork change or evidence-only change
- **WHEN** all checks pass and the candidate has no changes or only source evidence changes
- **THEN** staging succeeds and the report states the actual differences without inventing a visual change or requiring an image gate

#### Scenario: Baseline inputs and reviewed calibration
- **WHEN** staging uses a verified baseline
- **THEN** it retains all six exact metadata snapshots and baseline calibration; an explicit selection of reviewed updated calibration instead freezes and reconciles that configuration before a candidate can validate

#### Scenario: Fetch or candidate failure
- **WHEN** a required fetch, source integrity check, build or validation fails
- **THEN** the operation identifies the failing source or check, produces no validated candidate for publication, and leaves the active generation, pointer and declarations unchanged

### Requirement: Fresh sources and identities require reviewed admission
Fresh artwork sources SHALL follow reviewed admission: locked primary sources and required terms need identity, URL, revision where available, expected hash and provenance; raster tiles need reviewed calibration, exact URLs and frozen hash integrity, not prior byte approval. Supported artwork source identities SHALL be unique and complete. New unsupported artwork identities SHALL receive integration guidance, never become selectable; existing unsupported entries SHALL NOT alone block staging. Marker metadata source-map absence or new unsupported metadata maps SHALL NOT be treated as missing or unreviewed artwork identities.

#### Scenario: Changed locked source
- **WHEN** a locked source's observed identity or bytes differ from reviewed configuration
- **THEN** staging identifies the source and approved and observed hashes where available and refuses admission until the exact identity, revision where available, URL and hash are updated through reviewed source configuration

#### Scenario: Reviewed source matches
- **WHEN** a locked primary source or required terms document matches reviewed identity, revision where available, URL and expected hash, or raster tiles match reviewed calibration and exact configured URLs with verified acquired hashes
- **THEN** the candidate may use those bytes with recorded provenance; raster hashes prove frozen integrity without claiming pre-reviewed tile bytes, and URL drift or frozen-byte corruption is rejected

#### Scenario: Supported identity is invalid or a new unsupported identity appears
- **WHEN** a required supported artwork identity is missing, duplicate, ambiguous or malformed, or artwork discovery identifies an unsupported map absent from baseline metadata
- **THEN** the operation names the identity and problem; invalid supported artwork identities block staging, while a newly unsupported artwork identity is diagnosed as requiring separately authored integration and is not added to the candidate

#### Scenario: Metadata changes do not block artwork staging
- **WHEN** retained structurally valid metadata omits a supported map or includes a new unsupported map
- **THEN** artwork staging still applies its independent artwork admission checks without requiring the metadata map inventory to match historical content

### Requirement: Frozen evidence and calibration remain valid
The candidate SHALL carry verified build-read inputs, identities and hashes for offline reproduction; unread historical indexed inputs MAY remain absent. Existing artwork source, geometry, floor, frame and raster dependency checks SHALL remain effective. Artwork discrepancies SHALL name required review, not silently recalibrate or discard artwork ownership. Marker overrides are conditional on matching identity and placement assumptions and do not impose historical content equality. Same-source agreement SHALL NOT count as independent placement proof.

#### Scenario: Reproduction from frozen candidate
- **WHEN** a valid candidate is built and its temporary acquired inputs are removed
- **THEN** its carried build-read closure can reproduce it offline for the existing canonical supported artwork inventory, even if an unread historical indexed source was not carried

#### Scenario: Evidence is missing or corrupted
- **WHEN** a needed source, evidence or candidate output is missing or does not match its recorded hash
- **THEN** validation names the affected input and refuses publication

#### Scenario: Calibration or reviewed ownership no longer matches
- **WHEN** source artwork geometry, frame, floor or dependency conflicts with reviewed calibration
- **THEN** the operation identifies the affected map and property and blocks the invalid candidate until the applicable authored configuration is reviewed and updated

#### Scenario: Marker ownership no longer matches
- **WHEN** a reviewed marker identity, placement or assignment assumption changes or disappears in valid source metadata
- **THEN** the stale marker override is omitted and neither frozen reproduction nor artwork staging rejects the candidate for that historical difference

### Requirement: Explicit publication uses the staged candidate

A separate explicit publication operation SHALL verify the current active baseline and the named staged candidate, rehash and validate its closure before active writes, print the existing baseline-to-candidate report, and publish that same candidate through the existing promotion, asset-declaration, pruning and recovery behavior. It SHALL NOT rebuild after staging or claim that a person reviewed the candidate. An operator SHALL serialize all writers to a pack root.

#### Scenario: Candidate is explicitly published
- **WHEN** the operator invokes publication with a valid staged candidate and current verified baseline
- **THEN** the report compares those generations and the exact candidate is promoted, asset declarations are updated and superseded generations are pruned

#### Scenario: Corrupt candidate or invalid baseline
- **WHEN** the staged candidate or its evidence is altered, or the current baseline fails verification
- **THEN** publication fails before active writes, identifies the failure and leaves pointer, active generation and declarations unchanged

#### Scenario: Publication is interrupted
- **WHEN** the existing transaction fails during promotion, asset replacement or pruning
- **THEN** it reports the actual completed phase and recovery state without claiming success

### Requirement: Existing offline and metadata-only workflows remain independent
Offline check, default rebuild and metadata-only renewal SHALL use the verified active generation's own calibration, source lock and notices, not pending reviewed configuration for a different artwork candidate. They SHALL retain source-index integrity, reproducibility, six-source replacement and non-metadata preservation checks, while conditional marker overrides do not freeze historical metadata content.

#### Scenario: Pending source and calibration changes
- **WHEN** reviewed source locks, notices or calibration differ for a pending artwork candidate while the old generation remains active
- **THEN** offline check and default rebuild use the old verified generation without network acquisition, and metadata-only renewal retains its baseline context and six-source and non-metadata preservation gates

#### Scenario: Metadata-only preservation fails
- **WHEN** metadata-only renewal changes preserved artwork, calibration, notices or non-six source records
- **THEN** its existing validation rejects the candidate and active assets, pointer and declarations remain unchanged

### Requirement: Floor arrays preserve the reviewed bottom-to-top order
The builder SHALL write the floor array in the bottom-to-top order of its reviewed inventory. Validation SHALL reject a candidate whose floor order differs from its frozen calibration. The runtime SHALL preserve the array order for floor navigation, including the base's position. The order SHALL NOT replace the explicit base flag, change floor extents, or require a new manifest field.

#### Scenario: Base in the middle of a deck stack
- **WHEN** a reviewed inventory lists a lower floor, the base and a higher floor in that order
- **THEN** the prepared array preserves that order, and the app starts on the flagged base floor rather than the first array entry

#### Scenario: Floor order is changed after preparation
- **WHEN** a candidate swaps two floor records without the same swap in its frozen calibration
- **THEN** validation fails naming the map and does not promote the candidate

#### Scenario: Reordering does not change artwork or classification
- **WHEN** the pack is regenerated with an order-only change to its reviewed floor lists
- **THEN** floor IDs, attachments, extents, marker and label ownership, and artwork bytes and stacking are unchanged

### Requirement: An explicit offline rebuild may update only floor order
An explicit `maps:rebuild -- --reviewed-floor-order` SHALL apply the reviewed order to the verified active generation without acquiring inputs. It SHALL reject missing, additional or duplicate floor IDs and any permutation that would change additive raster stacking. It SHALL preserve every floor record, other calibration and source facts, artwork and other prepared outputs. Normal validation and publication checks SHALL still apply.

#### Scenario: A reviewed floor permutation is promoted
- **WHEN** the operator explicitly rebuilds with the same reviewed floor IDs in a new order and the new order preserves the existing additive raster overlay stack
- **THEN** the candidate preserves baseline floor records, non-floor calibration and artwork bytes, reports the reordered maps as floor-order changes, promotes the new array order, and reproduces on the default offline check

#### Scenario: The reviewed order is not a permutation
- **WHEN** a reviewed order drops, adds or duplicates a floor ID relative to the active calibration
- **THEN** the rebuild fails naming the map and leaves the active pointer and asset declarations unchanged

#### Scenario: The permutation would change raster stacking
- **WHEN** the reviewed floor order has the same IDs but would change the relative paint order of visible raster overlays on an additive map
- **THEN** the rebuild fails naming the map and leaves the active pointer and asset declarations unchanged

#### Scenario: The candidate drifts beyond the reorder
- **WHEN** the order-only rebuild changes an artwork hash, floor fact, non-calibration source record or other preserved value
- **THEN** it fails before promotion, naming the changed path or fact

### Requirement: A pack carries each map's place labels
Every map in a prepared pack SHALL carry a list of place labels, empty when its interactive metadata has none. Each label SHALL record its text, its source position projected like a marker position, its rotation in degrees, its relative size and the Blackgrid floors it belongs to. Labels SHALL keep their source order. The build SHALL read them only from the frozen interactive metadata (`metadata/maps.json`).

#### Scenario: Map with labels
- **WHEN** the pack is built from the frozen sources
- **THEN** Interchange carries 77 place labels, Customs 24 and Labs 31, in source order, with 303 labels across the 10 maps that have them

#### Scenario: Map without labels
- **WHEN** a supported map's interactive metadata has no labels, as Terminal, Icebreaker and Labyrinth do
- **THEN** that map carries an empty label list

#### Scenario: Missing optional fields
- **WHEN** a source label has no rotation or no size
- **THEN** it carries rotation 0 and size 80

#### Scenario: Numeric text field
- **WHEN** a source label gives its rotation as a numeric string such as `"-9"`
- **THEN** it carries rotation −9

### Requirement: A label's floors come from its height band
The builder SHALL hold a reviewed table that gives floors of maps with banded labels a height band, each matching one height in the interactive metadata; a floor left out gets no banded labels. A banded label SHALL belong to every floor whose band overlaps its band (missing bottom or top: unbounded); an unbanded label SHALL belong to the base floor. A label overlapping no floor band SHALL fail the build naming the map and label.

#### Scenario: Upper-floor label
- **WHEN** Interchange's "IDEA" has band 25–33 and the 2nd Floor overlay has band 25–34
- **THEN** "IDEA" belongs to that overlay only

#### Scenario: Label spanning floors
- **WHEN** Factory's "Office Building" has bottom −1 and top 10000
- **THEN** it belongs to the base floor and both upper floors

#### Scenario: Unbanded label
- **WHEN** a Customs label has no bottom and no top
- **THEN** it belongs to Customs' base floor only

#### Scenario: Label outside every floor
- **WHEN** a label's band overlaps no floor band of its map
- **THEN** the build fails naming the map and label text, and nothing is promoted

#### Scenario: Band edge
- **WHEN** Interchange's base band is −1000 to 25, its 2nd Floor overlay band is 25 to 34, and a label's band is 25–33
- **THEN** the label belongs to the overlay only, because a floor band includes its bottom and excludes its top

#### Scenario: Banded label without floor bands
- **WHEN** a map's labels carry bands and the table gives none of its floors a band
- **THEN** the build fails naming the map and the first such label

#### Scenario: Table drifts from the metadata
- **WHEN** a band in the table differs from the frozen metadata's height for the layer it is reviewed against
- **THEN** the fast test suite fails naming the map, floor and both bands

### Requirement: Malformed labels fail the build
A source label SHALL have non-empty text and a finite two-number position; rotation, size, bottom and top SHALL be finite numbers or numeric strings when present, and size SHALL be positive. A malformed label SHALL fail the build naming the map and label index; it SHALL NOT be skipped.

#### Scenario: Bad position
- **WHEN** a label's position has one number or a non-numeric entry
- **THEN** the build fails naming the map and label index

#### Scenario: Empty text
- **WHEN** a label's text is empty or only whitespace
- **THEN** the build fails naming the map and label index

### Requirement: The app loads only packs that carry labels
The app and the validator SHALL require a `labels` key on every map of a pack and SHALL validate every label before the map is used: non-empty text, finite position, rotation and size, a positive size, and floors that exist on that map. A map without the key, or with an invalid label, SHALL make the pack fail to load with a message naming the map and the problem.

#### Scenario: Current pack
- **WHEN** the app loads the active generation built by this change
- **THEN** every map loads with its labels

#### Scenario: Map without a labels key
- **WHEN** a version 5 manifest has a map entry without a `labels` key
- **THEN** validation and app loading both fail naming the map

#### Scenario: Label names an unknown floor
- **WHEN** a pack label lists a floor that its map does not have
- **THEN** the pack fails to load, naming the map and the floor

### Requirement: Validation re-derives labels from the candidate's own metadata
Pack validation SHALL extract and assign each map's labels again from the candidate's own `evidence/metadata/maps.json` with the builder's floor band table and SHALL require them to equal the manifest's labels. A mismatch SHALL fail validation naming the map, and nothing SHALL be promoted or published.

#### Scenario: Labels match their evidence
- **WHEN** a freshly built candidate is validated
- **THEN** every map's labels equal those derived from its own frozen metadata, and validation passes

#### Scenario: Labels differ from their evidence
- **WHEN** a candidate's labels differ from those derived from its own frozen metadata
- **THEN** validation fails naming the map, and nothing is promoted

### Requirement: The third-party notices credit the place labels
`THIRD_PARTY_NOTICES.md` SHALL credit the place labels: their source repository and file (`the-hideout/tarkov-dev`, `src/data/maps.json`), its MIT licence and copyright line, the pack path of that licence text (`evidence/terms/tarkov-dev-software-LICENSE.txt`), that the frozen URL and hash are in the pack's `evidence/sources.json`, and that Blackgrid claims no ownership of the place names. The pack's `NOTICE.txt` SHALL stay unchanged.

#### Scenario: Credit present
- **WHEN** the fast test suite runs
- **THEN** it finds the place label entry in `THIRD_PARTY_NOTICES.md` with the repository, file, licence and licence path

#### Scenario: Licence text missing from the pack
- **WHEN** the active pack lacks `evidence/terms/tarkov-dev-software-LICENSE.txt`
- **THEN** the same test fails naming that path

### Requirement: Prepared floor extents come from frozen interactive layers
The builder SHALL read each supported map's frozen interactive layer extents (`evidence/metadata/maps.json`), not root height ranges. Every layer with extents SHALL link to exactly one floor by a nonempty `svgLayer` and floor `id`, otherwise by a nonempty `tilePath` and `sourceTileUrl`. Each floor SHALL carry its extents, or an empty list. The builder SHALL normalize rectangle corners on both game axes and name the map and layer when linking fails.

#### Scenario: Every shipped multi-floor map carries extents
- **WHEN** the bundled generation is prepared from its frozen data
- **THEN** every map with multiple floors has at least one extent; Reserve includes bounded Bunkers extents and Streets has height-only extents

#### Scenario: Unlinked or ambiguous extent layer
- **WHEN** a layer with extents matches zero floors or more than one floor
- **THEN** the build fails naming the map and layer and no generation is promoted

#### Scenario: Tile identity fallback
- **WHEN** an extent-bearing layer on a vector map has an empty SVG ID and a tile path that matches one floor
- **THEN** the builder keeps that tile-backed floor and attaches the layer's extents to it

#### Scenario: Upstream corners are reversed
- **WHEN** a source rectangle's first corner is greater than its second on either axis
- **THEN** the prepared rectangle stores the minimum and maximum on that axis and preserves the covered game coordinates

### Requirement: Malformed source floor extents fail preparation
Omitted or empty source `bounds` SHALL mean height-only. Present non-list bounds, malformed or degenerate rectangles, and nonfinite or nonpositive height spans SHALL fail preparation with the map and layer named. A generic floor inventory error SHALL NOT mask this diagnostic.

#### Scenario: Malformed source extent
- **WHEN** an extent-bearing layer has a malformed height range or a `bounds` value that is present but null or invalid, and the source is also missing a required floor
- **THEN** preparation rejects that source naming the map and layer, without promoting a generation

### Requirement: Validation re-derives floor extents from candidate evidence
The validator SHALL derive the expected floor extents from the candidate's own frozen interactive metadata and reject a difference. Place-label floor assignment SHALL remain independent.

#### Scenario: Candidate extents differ from evidence
- **WHEN** a candidate's floor extents differ from those derived from its own frozen interactive source
- **THEN** validation fails naming the map and nothing is promoted

### Requirement: Pack loading rejects malformed floor extents
Each extent SHALL have finite height endpoints with a finite positive span and a `bounds` list containing zero or more rectangles with finite coordinates and finite positive spans on both axes. The app and validator SHALL reject missing `extents` or `bounds` lists and malformed extents, naming the map and floor. Only an empty bounds list means height-only in the prepared representation.

#### Scenario: Invalid extents do not load
- **WHEN** a floor has no `extents` list, an extent has no `bounds` list, or a height range or rectangle is malformed or degenerate
- **THEN** pack loading and candidate validation reject the pack and identify the map and floor

### Requirement: Offline rebuild migrates legacy floor calibration
Only rebuilding the verified v4 active generation SHALL translate legacy floor calibration to v5. The migration SHALL remove direct floor `heightBand` keys, preserve marker bands and ownership evidence and all non-calibration source bytes, and rebind the calibration source and output hashes and `sourceGeneration`. Candidate validation SHALL refuse legacy direct floor keys in v5 calibration or floor records without weakening reviewed artwork admission.

#### Scenario: Offline rebuild upgrades the prior generation
- **WHEN** the offline rebuild uses a verified version 4 incumbent
- **THEN** it writes valid v5 evidence with only legacy floor bands removed from calibration, retains nested marker evidence and all other source bytes, passes exact default artwork calibration admission, and the v5 generation reproduces byte-identically

#### Scenario: A v5 candidate retains a legacy floor band
- **WHEN** a candidate's v5 floor record or calibration holds a legacy direct `heightBand`, even with internally consistent hashes
- **THEN** validation rejects it naming the affected map and floor, without changing the active generation

### Requirement: Offline map preparation requests identify Targrid
When acquiring inputs or refreshing artwork, the map preparation tools SHALL identify their source requests with `User-Agent: Targrid/1 independent offline map preparation`. The product token SHALL NOT change source URLs, stored provenance, hashes, or the offline reproducibility check.

#### Scenario: An offline map preparation fetch identifies Targrid
- **WHEN** map preparation downloads a source for input acquisition or an artwork refresh
- **THEN** its GET carries `User-Agent: Targrid/1 independent offline map preparation`
