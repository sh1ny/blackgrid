# Prepared map packs delta

## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: Every compiled vector is bound to its source by recompilation

Validation SHALL recompile each vector component's compiler input, derived from its verified pinned source SVG, with the installed compiler. It SHALL reject the pack unless that output's exact SHA-256 matches the expected payload. No separate hash table of expected payloads SHALL be kept in the tool.

#### Scenario: Unmodified pack
- **WHEN** the installed compiler recompiles the pinned SVG to the expected payload
- **THEN** validation passes

#### Scenario: Substituted payload
- **WHEN** another component's valid `.vec` is presented as `artwork/interchange/Ground_Level.vec`
- **THEN** validation fails with an error naming `artwork/interchange/Ground_Level.vec`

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

### Requirement: Offline map preparation requests identify Targrid

Pinned artwork requests from the repository tools SHALL identify Targrid and use the runtime's fixed artwork request headers. Separate non-art acquisition requests SHALL identify `Targrid/1 independent offline map preparation`. The product token SHALL NOT change recorded URLs, provenance or hashes.

#### Scenario: An offline map preparation fetch identifies Targrid
- **WHEN** a repository map command fetches a missing pinned SVG or PNG
- **THEN** its request uses `User-Agent: Targrid/1`, the matching fixed `Accept`, and `Accept-Encoding: identity`

#### Scenario: Secondary source identifies Targrid
- **WHEN** separate preparation acquisition requests a reviewed non-art source
- **THEN** it sends `User-Agent: Targrid/1 independent offline map preparation` and cannot substitute that request for pinned artwork admission

## REMOVED Requirements

### Requirement: Only the active generation is ever used

**Reason**: The app no longer has an active bundled artwork generation. The active pack supplies control metadata, not map pixels.

**Migration**: Use the verified current or compatible earlier local artwork under “The app draws only verified local artwork.” Players with no usable local generation can install maps from Settings.
