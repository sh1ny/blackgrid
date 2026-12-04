# runtime-map-artwork Specification

## Purpose

Let players install reviewed map artwork on their PC without changing how Targrid draws maps or refreshes live marker data.

## Requirements

### Requirement: Artwork requests stay within the release allowlist

Map installation SHALL request only release-pinned SVG and PNG inputs, by HTTPS GET on `assets.tarkov.dev` or `raw.githubusercontent.com`. It SHALL send a fixed `Accept` for each source format and `Accept-Encoding: identity`. It SHALL NOT send credentials, follow redirects, or make automatic retries. Live marker data and terms are not part of this download.

#### Scenario: An allowed source is requested
- **WHEN** a player starts installation and an artwork source is not in the verified cache
- **THEN** the app requests its pinned HTTPS URL from the allowed host with the fixed headers and without credentials

#### Scenario: A vector has served and repository URLs
- **WHEN** the release records a repository revision for an SVG, including Interchange
- **THEN** the plan uses the pinned GitHub raw URL at that revision, not the mutable served URL

#### Scenario: Unapproved request target
- **WHEN** a source names another host, a URL with user information, or a scheme other than HTTPS
- **THEN** installation refuses that source before making a request and reports the failure

#### Scenario: A pinned URL redirects
- **WHEN** an allowed URL returns a redirect, including to another allowed host
- **THEN** the app refuses the response and sends no follow-up request

### Requirement: Artwork downloads are bounded

One installation SHALL make at most four simultaneous requests. It SHALL refuse more than 8 MiB of decoded body data for any source or 128 MiB over the installation. A reused cached source consumes no network allowance.

#### Scenario: Shared sources stay within the limits
- **WHEN** several floors or maps need the same pinned source bytes
- **THEN** the installation requests the hash at most once and shares the verified result without exceeding the request limit

#### Scenario: A body or the total exceeds its limit
- **WHEN** the received bytes would exceed either byte limit, including without a usable length header
- **THEN** the app stops accepting the transfer, reports the limit, and does not publish the affected map

### Requirement: Only pinned artwork enters the cache

The app SHALL keep sources matching the release's file SHA-256. Only PNGs may qualify instead by the exact canonical RGBA8 pixel SHA-256 of a static 256×256 tile. Canonicalization SHALL zero RGB only at alpha zero. The app SHALL discard the received encoding in that case and cache only a fresh canonical PNG matching the release's canonical file hash. It SHALL recheck cached bytes before reuse.

#### Scenario: Resume with verified cached artwork
- **WHEN** a player explicitly retries an interrupted installation and some needed sources match their pins in the cache
- **THEN** those sources are reused without a request, and only missing or invalid sources are fetched

#### Scenario: An equivalent PNG is re-encoded
- **WHEN** a PNG's file hash differs but its canonical pixels match the reviewed pin
- **THEN** the app keeps only the verified canonical PNG, including for tiles used as transparent witnesses, and can reuse that cache entry without fetching again

#### Scenario: A source does not match an authorized representation
- **WHEN** an SVG file hash differs, or a PNG neither matches its file pin nor decodes to the pinned canonical pixels
- **THEN** the app rejects the response and reports the failure; a previous verified map stays usable, an earlier local map is labelled as such, and a map with no usable source is unavailable

#### Scenario: A cached file is damaged
- **WHEN** a cached file does not hash to its authorized representation
- **THEN** the app does not prepare from that file and can accept only a replacement matching a release pin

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

### Requirement: A map is available as soon as its generation commits

The app SHALL publish each complete verified map on its own and leave its previous usable source available until then. Staging SHALL stay invisible after interruption or restart. A map-specific failure SHALL not block independent maps. The total cap, cancellation, deadline or unavailable store SHALL stop the run. Only one window SHALL install into a profile at a time.

#### Scenario: A map becomes ready while more are queued
- **WHEN** the first map verifies and its generation is committed while more maps are waiting or being installed
- **THEN** the player can use it without waiting for the others or reopening Targrid

#### Scenario: A replacement download is interrupted
- **WHEN** a download stops before a replacement map is committed
- **THEN** that map still opens from its previous usable source, and a map committed earlier in the run remains available after restart

#### Scenario: Currently displayed artwork is replaced
- **WHEN** a replacement for the currently displayed map is ready
- **THEN** the displayed scene stays usable until its replacement scene is ready and never mixes new artwork with the previous generation's geometry

#### Scenario: An independent map follows a failed map
- **WHEN** a map fails its source or output verification and a queued map does not need the failed source
- **THEN** the failed map keeps its prior availability, the queued map proceeds, and a failed shared source is not requested again in that run

#### Scenario: Another window is installing
- **WHEN** a player starts an installation and another Targrid window already holds the profile's writer
- **THEN** the second window sends no artwork requests, keeps its maps usable, and says an installation is running in another Targrid window rather than marking any map as failed

#### Scenario: Another window finished installing
- **WHEN** another Targrid window has committed maps and its installation has ended, and the player starts installation in this window
- **THEN** this window uses those maps without requesting their sources and installs only maps that are not current

### Requirement: Artwork download starts only with consent

Before requesting artwork the app SHALL name tarkov.dev and GitHub. On first run it SHALL offer Download maps and Not now. Download maps SHALL start the installation and open Settings at Maps. Not now SHALL be remembered per profile without starting any request. Maps in Settings SHALL remain available to start or retry installation.

#### Scenario: Player accepts first-run download
- **WHEN** the player presses Download maps in the host-naming first-run prompt
- **THEN** one installation starts, Settings opens at Maps, and the player can leave it while installation continues

#### Scenario: Player postpones download
- **WHEN** the player chooses Not now and later restarts Targrid
- **THEN** no artwork request has been sent, the prompt is not repeated, and the Maps action can start installation

#### Scenario: The app cannot remember postponement
- **WHEN** the player chooses Not now and the app cannot record the choice on disk
- **THEN** the app reports that it could not save the choice and still sends no artwork requests

#### Scenario: Repeated action during installation
- **WHEN** the install action is invoked again while the install is running
- **THEN** the app keeps one installation and does not enqueue a second one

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
