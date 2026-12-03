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

Validation SHALL recompile each vector component's compiler input, derived from its verified pinned source SVG, with the installed compiler. It SHALL reject the pack unless that output's exact SHA-256 matches the expected payload. No separate hash table of expected payloads SHALL be kept in the tool.

#### Scenario: Unmodified pack
- **WHEN** the installed compiler recompiles the pinned SVG to the expected payload
- **THEN** validation passes

#### Scenario: Substituted payload
- **WHEN** another component's valid `.vec` is presented as `artwork/interchange/Ground_Level.vec`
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

A check SHALL verify the active manifest's content id and exact carried file closure, rebuild from its metadata and verified pinned sources, and compare the resulting manifest ignoring only toolchain provenance. It SHALL verify every rebuilt artwork output against its pinned original or the canonical hash authorized for the exact input representation used. It SHALL run in CI and SHALL NOT modify tracked files.

#### Scenario: Toolchain update with identical output
- **WHEN** a different toolchain prepares the same pack and every output matches its pinned representation
- **THEN** the check passes and prints the generation id and actual toolchain provenance; it states whether any canonical equivalents were used, and the repository is unchanged

#### Scenario: Toolchain update that changes output
- **WHEN** a new compiler version changes the bytes of `artwork/woods/Ground_Level.vec`
- **THEN** the check fails, reports Woods and the changed path, names `mise run maps:rebuild`, and leaves the repository and `assets/maps/active.json` unchanged

#### Scenario: A needed input is not carried
- **WHEN** a source the build needs has neither a verified cached representation nor a response that passes admission
- **THEN** the check fails naming the source and does not change the active generation

#### Scenario: Committed evidence was edited
- **WHEN** a committed evidence file no longer matches the hash in the generation's source index
- **THEN** the check fails with an error naming that file

#### Scenario: Committed output was edited
- **WHEN** a carried control file is edited in place or any extra file is added to the active generation folder
- **THEN** the check fails before rebuilding, with an error naming that file

#### Scenario: Manifest no longer matches its generation id
- **WHEN** the active manifest is rewritten in place so its hash differs from the generation id in `assets/maps/active.json`
- **THEN** the check fails before rebuilding, with an error naming the generation id

### Requirement: One command rebuilds and promotes the committed pack

A rebuild command SHALL refuse interrupted-promotion leftovers, verify the committed generation and asset markers, and rebuild from verified pinned sources. Only a validated art-free result SHALL replace the active generation. It SHALL update the asset declarations, delete every superseded generation, report changes by map and floor, and require the owner's check when anything but provenance changed.

#### Scenario: Only provenance changes
- **WHEN** the rebuilt manifest is identical to the active generation's apart from the toolchain record, even if cache representations differ
- **THEN** the generation is promoted with only control assets, the prior folder is removed if superseded, and the report does not ask for the owner's check

#### Scenario: Manifest values change without a file change
- **WHEN** the rebuild changes the display crop of `thelab` and no output hash
- **THEN** the report names `thelab` and its changed value and calls for the owner's check before merge

#### Scenario: Artwork bytes change
- **WHEN** the rebuild changes the expected compiled vector bytes of `artwork/woods/Ground_Level.vec`
- **THEN** the report identifies the path and floor and calls for the owner to check Woods before merge; authorized PNG representation changes alone do not count as artwork changes

#### Scenario: Validation fails
- **WHEN** the rebuilt candidate fails validation
- **THEN** nothing is promoted or deleted, the active generation, pointer and app assets stay unchanged, the command exits non-zero with the validation error, and any candidate folder is kept and named for inspection

#### Scenario: Asset declaration markers missing
- **WHEN** `pubspec.yaml` lacks the begin or end marker of the generated map asset block, or has either twice
- **THEN** the command fails before rebuilding, with an error naming the marker, and nothing under `assets/maps/` changes

#### Scenario: Interrupted earlier promotion
- **WHEN** `assets/maps/active.next.json` or a `versions/.<id>.staging` folder for any id is left from an interrupted promotion
- **THEN** the command fails before rebuilding, names the leftover path, and changes nothing under `assets/maps/`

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

Metadata-only refresh SHALL preserve the baseline's artwork pins, notices, calibration, map geometry, artwork frames, crops, floor inventory, place labels and rendering metadata. Historical floor overrides apply only while marker identity and placement match. Non-metadata drift SHALL block promotion. Metadata changes retain the change report and owner check.

#### Scenario: Metadata changes without artwork changes
- **WHEN** refreshed marker data changes map records but every preserved property matches the baseline, including original and canonical pins
- **THEN** the new art-free generation carries those unchanged properties, the report names changed maps, and the owner check remains required

#### Scenario: Artwork or calibration drifts
- **WHEN** a candidate changes a preserved artwork pin, notice, frame, crop, geometry, floor inventory, label or rendering property
- **THEN** validation names the changed property and leaves the active generation, pointer and asset declarations unchanged

#### Scenario: Reviewed floor ownership no longer matches
- **WHEN** refreshed data removes a reviewed floor-assigned marker or changes the review assumptions
- **THEN** renewal does not restore the marker or force the old assignment; it uses the usual floor policy without changing calibration or rejecting valid content

### Requirement: Fresh artwork is staged independently of publication

Artwork refresh SHALL build and validate an art-free candidate from active artwork pins or separately reviewed replacement pins, and report differences by map and floor. It SHALL keep the baseline's six exact regular-mode marker inputs and its calibration by default. It SHALL leave the active generation, pointer and asset declarations alone.

#### Scenario: Changed artwork stages without publication
- **WHEN** separately reviewed replacement sources pass admission and the candidate validates
- **THEN** staging reports changed maps, floors, files and manifest values without changing the active generation or its declarations

#### Scenario: No artwork change or evidence-only change
- **WHEN** the staged candidate has unchanged artwork or changes only source evidence
- **THEN** staging reports the actual differences and does not claim a visual change

#### Scenario: Baseline inputs and reviewed calibration
- **WHEN** staging uses a verified baseline
- **THEN** it retains all six exact metadata snapshots and calibration unless expressly given separately reviewed calibration, which must be validated before staging

#### Scenario: Fetch or candidate failure
- **WHEN** a required download, pin, build or validation check fails
- **THEN** staging names the source or check, produces no validated candidate, and leaves the active generation, pointer and declarations unchanged

### Requirement: Fresh sources and identities require reviewed admission

New artwork SHALL have reviewed identities, carrier URLs, available revisions, hashes and provenance before staging. SVG and required terms remain exact-byte. New original and pixel pins for PNGs SHALL come only from separately reviewed, hash-pinned originals; unpinned visible pixels SHALL NOT be admitted. Supported identities SHALL be unique and complete; unsupported new artwork SHALL require separate integration.

#### Scenario: Changed locked source
- **WHEN** a locked source's observed identity or bytes differ and no pinned PNG equivalent applies
- **THEN** staging identifies the source and refuses it until exact identity, revision where available, URL and hashes are reviewed

#### Scenario: Reviewed source matches
- **WHEN** a locked SVG or terms source matches its reviewed record, or a pinned tile matches an authorized representation and reviewed calibration
- **THEN** staging can use it with its reviewed original source identity and provenance, and refuses URL drift or damaged cached bytes

#### Scenario: Supported identity is invalid or a new unsupported identity appears
- **WHEN** a supported artwork identity is missing, duplicate, ambiguous or malformed, or reviewed source metadata names a new unsupported map
- **THEN** staging names the identity; invalid supported identities block staging and unsupported maps require separately authored integration without being added to the candidate

#### Scenario: Metadata changes do not block artwork staging
- **WHEN** valid retained marker data omits a supported map or includes an unsupported map
- **THEN** the artwork admission check does not require marker identities to match historical content

### Requirement: Frozen evidence and calibration remain valid

A candidate SHALL carry verified non-art build inputs and the identities and hashes of its pinned artwork closure. Unread historical entries may remain unresolved. Existing artwork geometry, calibration, floor and dependency checks and conditional marker overrides remain in force. Same-source agreement is not independent placement proof.

#### Scenario: Reproduction from frozen candidate
- **WHEN** temporary build files are removed and the candidate's pinned artwork sources are in the verified cache
- **THEN** its carried evidence and cache can reproduce all supported maps without network requests, regardless of unused indexed sources

#### Scenario: Evidence is missing or corrupted
- **WHEN** needed evidence, source bytes or rebuilt output fails its required hash or representation check
- **THEN** validation names the affected file and refuses publication

#### Scenario: Calibration or reviewed ownership no longer matches
- **WHEN** artwork geometry, frame, floor or dependency conflicts with reviewed calibration
- **THEN** the operation names the affected map and blocks the candidate without silently recalibrating

#### Scenario: Marker ownership no longer matches
- **WHEN** reviewed marker placement assumptions no longer match current valid source data
- **THEN** the stale override is omitted without blocking staging or inventing the marker

### Requirement: Explicit publication uses the staged candidate

Publication SHALL verify the active pack and named candidate, re-derive the candidate in temporary space from authority independent of the staged files, and compare the complete staged controls and output hash oracle. It SHALL then promote exactly the verified staged controls without artwork. Pack writers SHALL be serialized.

#### Scenario: Candidate is explicitly published
- **WHEN** the named stage's controls and oracle match those re-derived from verified pinned sources using the active baseline and separately reviewed replacements, if any
- **THEN** publication reports the changes and promotes exactly the staged controls, updates declarations and prunes superseded generations

#### Scenario: Corrupt candidate or invalid baseline
- **WHEN** a staged manifest, source index, PNG pins or evidence was altered after staging, including a change whose self-described hashes agree, or the active baseline fails verification
- **THEN** publication fails before active writes, names the invalid stage or baseline, and leaves the pointer, active generation and declarations unchanged

#### Scenario: Publication is interrupted
- **WHEN** the existing transaction fails during promotion, asset replacement or pruning
- **THEN** it reports the actual completed phase and recovery state without claiming success

### Requirement: Existing offline and metadata-only workflows remain independent

Check, default rebuild and metadata-only renewal SHALL use the active pack's verified calibration, source records and notices, not pending reviewed configuration for another artwork candidate. They SHALL preserve source integrity, reproducibility, reviewed six-source replacement and non-metadata preservation. A warm verified cache SHALL allow an offline run.

#### Scenario: Pending source and calibration changes
- **WHEN** reviewed staging configuration differs from the still-active generation
- **THEN** check and default rebuild use the active generation and its pins; metadata-only renewal retains its baseline context and six-source and preservation gates

#### Scenario: Metadata-only preservation fails
- **WHEN** metadata renewal changes a preserved artwork, calibration, notice or non-six source record
- **THEN** validation rejects it without changing the active assets, pointer or declarations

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

`maps:rebuild -- --reviewed-floor-order` SHALL apply only a reviewed permutation to the verified active pack. It uses its pinned artwork, rejects missing, additional or duplicate floor IDs or a change to additive raster stacking, and preserves every floor record and other artwork, calibration and source fact.

#### Scenario: A reviewed floor permutation is promoted
- **WHEN** a reviewed order contains the same floors and preserves additive overlay stacking
- **THEN** only reviewed floor order and its bound records change, the report names the reordered maps, and the result reproduces on the default check

#### Scenario: The reviewed order is not a permutation
- **WHEN** a reviewed order drops, adds or duplicates a floor ID
- **THEN** the rebuild fails naming the map without changing the active pointer or declarations

#### Scenario: The permutation would change raster stacking
- **WHEN** the order changes the relative paint order of visible additive overlays
- **THEN** the rebuild fails naming the map without changing the active pointer or declarations

#### Scenario: The candidate drifts beyond the reorder
- **WHEN** a candidate changes an artwork hash, floor fact, non-calibration source record or other preserved value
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

Pinned artwork requests from the repository tools SHALL identify Targrid and use the runtime's fixed artwork request headers. Separate non-art acquisition requests SHALL identify `Targrid/1 independent offline map preparation`. The product token SHALL NOT change recorded URLs, provenance or hashes.

#### Scenario: An offline map preparation fetch identifies Targrid
- **WHEN** a repository map command fetches a missing pinned SVG or PNG
- **THEN** its request uses `User-Agent: Targrid/1`, the matching fixed `Accept`, and `Accept-Encoding: identity`

#### Scenario: Secondary source identifies Targrid
- **WHEN** separate preparation acquisition requests a reviewed non-art source
- **THEN** it sends `User-Agent: Targrid/1 independent offline map preparation` and cannot substitute that request for pinned artwork admission

### Requirement: The active pack records downloaded artwork without carrying it

The active pack SHALL mark its artwork as downloaded and bind the complete source and output hash inventories and canonical PNG pins to its content-addressed generation. It SHALL retain the metadata, toolchain provenance, calibration and source provenance needed to reproduce the maps, without carrying map artwork, source copies, compiler intermediates or raster witnesses.

#### Scenario: Art-free generation
- **WHEN** a downloaded-art pack is built and promoted
- **THEN** its tracked and bundled files contain the active pointer and required control data, omit all artwork bytes, and preserve the original artwork hashes even when a canonical cache representation was used

#### Scenario: An unexpected file or unbound pin is present
- **WHEN** the active pack contains an unexpected file or its canonical PNG pin table is missing or does not match the manifest binding
- **THEN** validation fails with the offending file or binding named

### Requirement: Repository commands use the same pinned artwork admission as the app

The repository map check, rebuild and artwork staging SHALL use the app's approved artwork carriers, fixed headers, bounds, and exact-byte or canonical PNG admission. Cache entries SHALL be rehashed before use. Cache presence SHALL NOT change source or output pins. An Actions cache keyed to the reviewed inputs SHALL cache only verified source representations, not prepared output.

#### Scenario: Verified cache hit
- **WHEN** each required source is present as a pinned original or pinned canonical PNG
- **THEN** the commands can prepare from the cache without making an artwork request, including for tiles used as transparent witnesses

#### Scenario: Cold or damaged cache
- **WHEN** a required source is missing or its file no longer hashes to an authorized representation
- **THEN** the command requests only the approved carrier; an exact byte match is stored unchanged, an equivalent PNG is stored only as the pinned canonical PNG, and a mismatch, redirect or changed visible pixel fails without publishing or caching that response

### Requirement: Warm validation proves the canonical PNG encoder

`maps:check` and release-mode qualification SHALL regenerate canonical PNG bytes from every distinct pinned PNG in the verified cache and compare them with the current canonical file pins, even when the cache itself contains pinned canonical files. Provenance SHALL record the encoder's resolved dependencies and Dart SDK, without an exact-version gate.

#### Scenario: Cached representations still canonicalize identically
- **WHEN** a warm cache holds a mix of original and canonical PNGs
- **THEN** the check proves each canonical output against its pin without an artwork request, and the report identifies the toolchain used

#### Scenario: The encoder changes canonical bytes
- **WHEN** the installed encoder writes different canonical bytes from the same authorized pixels
- **THEN** the check identifies the affected pin and directs the operator to a reviewed encoder migration, not `mise run maps:rebuild`, and leaves all pins unchanged

#### Scenario: An encoder migration retains reviewed pixels
- **WHEN** a separately reviewed encoder migration derives a replacement canonical file pin from an authorized representation
- **THEN** an independent decoder confirms identical pinned pixels and the migration leaves the original file pin and pixel pin unchanged

### Requirement: The app draws only verified local artwork

The app SHALL prefer each map's verified current local generation, then its latest verified compatible earlier generation. Current means a matching map record and verified output inventory, including authorized PNG representations. The app SHALL label earlier maps and offer replacements. It SHALL read no staged or bundled map artwork. The active metadata pack retains preparation version 5 and the complete map set.

#### Scenario: Active metadata loads on an empty profile
- **WHEN** an art-free version 5 pack is valid and no local generation has been installed
- **THEN** the app can list the maps, offers the first-run download, and does not try to read artwork from the bundle

#### Scenario: Local artwork is installed for some maps
- **WHEN** the local store has a valid current generation for Woods but not for Customs
- **THEN** Woods draws from its verified files and Customs is unavailable with a way to open Maps in Settings

#### Scenario: A local map installed from canonical PNGs is current
- **WHEN** a local map matches the running release and its receipt identifies verified canonical PNGs where the release allows them
- **THEN** the app uses it as current; a receipt that misstates its representation does not make the map current

#### Scenario: The newest local artwork is unusable
- **WHEN** the newest published local generation fails verification
- **THEN** the app uses its next usable local source, if any, and never reads staged or bundled artwork

#### Scenario: An older installed map remains available
- **WHEN** no local generation matches the current release but an earlier compatible Woods generation still verifies
- **THEN** Woods remains usable and labelled as an earlier version, and an explicit install attempts the current one

#### Scenario: Active generation is broken
- **WHEN** the active pack's control data cannot be loaded
- **THEN** the app reports the load error and does not open a different bundled pack

#### Scenario: Older preparation version
- **WHEN** the bundled manifest declares preparation version 4
- **THEN** the app refuses it with an error naming the preparation version and candidate validation refuses it as unsupported
