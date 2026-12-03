# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The bundle-only byte reader and scene loader (`lib/maps/prepared_map_loader.dart:31–47`, `lib/maps/native_map_scene.dart:118–155`) gain an installer, worker and file store. |
| T2 State | Yes | The existing immutable bundled inventory (`lib/maps/prepared_map.dart:76–103`) gains persistent cache and installation state. |
| T3 Concurrency | Yes | One new preparation isolate and bounded HTTP work run alongside the fenced scene demand (`lib/application/map_controller.dart:647–677`). |
| T4 Boundaries | Yes | Pinned public HTTPS sources and a new local generation store, distinct from the committed v5 pointer and manifest (`lib/maps/prepared_map_loader.dart:62–88`). |
| T5 Volume | Yes | A raster floor has 256 input slots (`tool/maps/pack.dart:1329–1350`); the installer must not buffer all downloaded sources or accumulate old generations. |
| T6 Risk | Yes | Network bytes would otherwise reach the SVG compiler or PNG decoder (`tool/maps/pack.dart:1046–1099`, `1329–1338`); interruption must not replace good files. |

TIER: FULL

## Context

- The bundled reader accepts one active version, parses the full supported-map set and validates referenced output paths and codec format (`lib/maps/prepared_map_loader.dart:62–107`, `109–147`). The renderer keys the native LRU by asset path and fences native decode after an asynchronous byte read (`lib/maps/native_map_scene.dart:110–143`, `147–177`).
- The offline tool's candidate build reads frozen calibration and interactive metadata, plus separate regular marker and quest dictionaries (`tool/maps/pack.dart:976–1004`). Its per-map body reconciles the scene, normalizes SVGs, compiles components and inspects raster floors and dependencies (`tool/maps/pack.dart:1033–1109`, `1122–1169`). It preserves SVG layer order, observes tile alpha, and emits original visible PNG bytes (`tool/maps/pack.dart:1056–1065`, `1329–1364`, `1389–1417`). The full tool also carries non-tile evidence and writes notices and a manifest (`tool/maps/pack.dart:1210–1241`).
- `FrozenInputs.fromGeneration` resolves original raster sources by hash through visible outputs and transparent-tile witnesses (`tool/maps/pack.dart:185–229`). Interchange has a mutable `url` and a separate commit-specific `repositoryUrl` (`assets/maps/versions/61e9616110fc14be4f9381a2270bdcb8f7b0229fbec9faaff91e25ba2ac4c2d8/evidence/sources.json:50–57`); the reviewed config uses the latter (`tool/maps/calibration.dart:36–44`, `102–108`). Terms are evidence in the full repository pack (`tool/maps/pack.dart:1182–1195`, `1210–1222`).
- Change 1's shared GET disables redirects, refuses unusable non-200s, handles a matching ETag and caps decoded bytes before buffering each chunk (`lib/data/conditional_download.dart:60–100`).
- `AppServices` wires the UI-isolate map/resource owner (`lib/application/app_services.dart:84–94`) and resolves the Targrid profile through `LocalPaths` (`lib/application/app_services.dart:319`, `lib/data/local_paths.dart:28–45`). Its map boot path waits for the bundled inventory (`lib/application/app_services.dart:363–378`). A marker mode selection currently resets and refreshes against a pack object (`lib/application/live_map_data_controller.dart:120–166`, `171–201`); an artwork-only change must not call that entry point as though the mode changed.
- The shell already retargets a Settings section and preserves Back's origin (`lib/ui/shell.dart:139–157`). Reuse the Settings section/row rules (`DESIGN.md:571–587`), text-labelled state and banners (`DESIGN.md:448–456`, `474–480`), and the existing alert dialog with quiet and filled actions (`lib/ui/stats_dialog.dart:133–151`). No new token or widget pattern.

## Decisions

### D1: The release authorizes artwork; one shared preparer derives it

- **Choice:** Treat the release's v5 map records, output hashes, source index, frozen calibration, interactive metadata and runtime PNG pins as trusted inputs, not editable remote metadata. Derive plans from those files; admit only SVG paths and exact floor/dependency tile paths used by preparation. Factor the per-map artwork operation, PNG and vector handling out of `tool/maps/` into a pure Dart app library shared by the existing commands and runtime. The app supplies verified cached artwork, verifies the scene and complete output closure and publishes only a match. Qualify through a Dart AOT executable using the same production entry point and local fixtures for both original and canonical PNG representations.
- **Rejected:** Ship a separate compiler or rebuild the whole repository pack with downloaded regular marker snapshots and terms. Those inputs are not drawing bytes, and the full tool's terms include a host outside the app allowlist. Copying prepared outputs instead would not prove the app reproduces them.
- **Reversal cost:** high; source authority and parity are release contracts. AOT qualification settles byte parity for originals and canonical output parity for re-encoded PNGs.
- **Important:** yes — release and trust interface.
- **Chosen by:** user.

### D2: Install and switch one immutable map at a time

- **Choice:** Commit each complete verified map independently. A local map is current only if its canonical map record, codec and verified output inventory match the running release's per-map plan, including authorized PNG representations. Prefer the current local map, then the current bundle, then the latest verified compatible older local map. Label an older map when it is in use, and offer the current install in Settings. If the current source fails verification and none of these sources is usable, report the map as unavailable. Keep the map record and its byte source together. Swap the selected map and its new scene together, without changing files that readers can still reach.
- **Rejected:** A full-pack commit hides ready maps until the last one passes. Overwriting files in place exposes partial output. Always preferring local maps can hide a newer release; refusing all older generations would leave offline players without a map after the bundle stops carrying artwork.
- **Reversal cost:** high; the directory layout, handoff and recovery depend on the commit unit.
- **Important:** yes — persistent store interface and visible per-map readiness.
- **Chosen by:** user.

### D3: Use exact host pins with bounded concurrent GETs

- **Choice:** Admit only the release's exact HTTPS targets on `assets.tarkov.dev` and `raw.githubusercontent.com`, with a fixed `Accept` value per source format and `Accept-Encoding: identity`. Use the shared bounded GET and common byte ceiling. Intern identical pin hashes and fetch at most four sources at once for the current map. A verified cache hit skips HTTP. A map-specific failure does not stop independent maps and never leads to a second request for the same failed hash in that run. Only the aggregate cap, cancellation, the deadline or unavailable storage stops the run.
- **Rejected:** Serial GETs take longer for raster maps. Redirects, a remote lock, or alternate hosts widen authority. Stopping at the first map failure leaves independent maps uninstalled.
- **Reversal cost:** medium; changing the approved network boundary requires a new review and disclosure.
- **Important:** yes — public network contract and security.
- **Chosen by:** user.

### D4: Consent at startup; progress in the existing Maps section

- **Choice:** Once per profile show the existing Ember dialog with named hosts, Download maps and Not now. Dismissal by Escape or outside the dialog is equivalent to Not now. Either action records that the prompt was seen. Download maps begins the operation and retargets existing Settings to Maps. Show per-map queued, downloading, preparing, ready or failed text in existing rows alongside actual prior availability; retry is explicit from Maps. Keep Save marker filters and keep Refresh map data in its own existing section.
- **Rejected:** Prompt when the player first opens Map instead of at startup; run downloads before consent; keep progress in a modal that prevents using a finished map.
- **Reversal cost:** medium; first-run state persists and users see this behavior.
- **Important:** yes — changes first-run behavior and Settings.
- **Chosen by:** user.

### D5: One writer, with other windows free to read

- **Choice:** Take a non-blocking OS-exclusive install lock per profile. A second window keeps its maps, sends no artwork requests and says installation is running in another Targrid window. Protect published generations with OS-backed read leases so one window cannot prune files another is drawing.
  Each install action first re-resolves every map from the store under D2 and binds newly committed generations without requests. The contention message says this window will use the other window's maps after that installation ends and the player presses Download maps again or restarts.
- **Rejected:** Block other Targrid windows from opening. The installer needs one writer, not one app window.
- **Reversal cost:** medium; the store and readers share the locking protocol.
- **Important:** yes, affects concurrent use of the app.
- **Chosen by:** user.

### D6: Keep the committed baseline and pin canonical PNG pixels as well as bytes

- **Choice:** Leave the bundled artwork and all existing hashes unchanged. Derive a versioned runtime-only pin table from the committed originals, including transparent witnesses. Key each row by the original source file SHA-256 and store two SHA-256 values: the canonical RGBA pixel hash and the deterministic canonical PNG file hash. Ship those hashes, not new artwork or remote authorization. Exact-byte matches stay byte-identical. An otherwise different PNG may enter the cache only as canonical PNG bytes; an SVG must always hash exactly to its source pin. Re-encoding must not cause another request, and a visible change keeps only the fallback allowed by D2.
- **Rejected:** An artwork refresh would only repin mutable encodings. Byte-only admission would still block installs after harmless re-encoding. Accepting new visible pixels or copying a bundled tile at install time would break the reviewed-source contract.
- **Reversal cost:** high; the canonical rule and its pins participate in release, cache and generation verification.
- **Important:** yes — source admission and release proof.
- **Chosen by:** user after the source and pixel audit.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Release scope | Runtime first, bundled fallback until change 3 | Remove bundles now or release alone | High | Yes | User |
| S2 | Consent | Player starts artwork; marker refresh separate | Automatic or combined download | Medium | Yes | User |
| D1 | Release trust and proof | Local pins, shared artwork preparer, AOT reproduction | Full repository pack at runtime or a copied preparer | High | Yes | User |
| D2 | Publication | Current local, current bundle, then labelled verified older local | Whole-pack gate, in-place writes or always preferring old local | High | Yes | User |
| D3 | Requests | Exact hosts, shared cap, bounded GETs; independent maps continue | Serial GETs, expanded authority or stop at first map failure | Medium | Yes | User |
| D4 | First run | Startup dialog, remembered dismissal, progress in Maps | Delay until Map or block browsing with progress | Medium | Yes | User |
| D5 | Profile concurrency | One installer while other windows continue to read | Block the second app window | Medium | Yes | User |
| D6 | Raster drift | Keep baseline; require exact file or canonical pixel and file pins | Refresh the artwork or accept unreviewed content | High | Yes | User |

## Assumptions

- **A1:** Each chosen carrier must still yield its exact SVG bytes or an approved PNG representation under D6. Fixtures prove identity, not current upstream availability. The first audit found 122 differing file hashes among 1,186 exact carriers: two transparent witnesses and 120 drawn tiles. A read-only follow-up found no visible or alpha differences in the 120 current tiles, and four Icebreaker byte hashes matched again. Before ship, prove that the exact carrier for each needed pin is admissible under the production header and hash rules while the owner is not playing. Includes the blank witnesses; a genuine mismatch requires source review, not new pins or hosts.
- **A2:** Measured at the assigned baseline using the frozen source index, manifest and tracked fixture file lengths: 7,434 needed paths share 1,186 hashes and 50,130,575 original source bytes. The largest original source is 329,340 bytes. Original artwork outputs total 55,981,915 bytes; Ground Zero is the largest map at 15,965,411 bytes. The 36,277,152-byte manifest fits its own limit. Record each canonical PNG file size in the pin table. The fast fixture check must cover all-original, all-canonical, and the per-file maximum across both representations for the largest body, distinct-source sum, largest map output set and total output set, including receipts, witnesses and control documents. Do not raise a cap without an owner decision.

## Carried constraints

- **C1:** The existing repository pack format, offline tooling behavior and art bundle remain unchanged in this change; there is no intervening release. Kind: deliberate gap. Destination: ADR 0062.
- **C2:** Artwork requests do not gather marker snapshots, notices or terms, follow redirects or add fallback URLs outside the release. Kind: invariant. Destination: spec: specs/runtime-map-artwork/spec.md → Requirement: Artwork requests stay within the release allowlist.
- **C3:** Cached response bytes are never authority without a release-pinned file hash for an authorized representation, including on restart. Kind: invariant. Destination: spec: specs/runtime-map-artwork/spec.md → Requirement: Only pinned artwork enters the cache.
- **C4:** Runtime and tools share the artwork operation; bundled paths are not a prepared-output source for runtime installation. Kind: invariant. Destination: ADR 0062.
- **C5:** Do not publish a map until the whole generation verifies; do not invalidate a still-readable generation before handoff. Kind: invariant. Destination: spec: specs/runtime-map-artwork/spec.md → Requirement: A map is available as soon as its generation commits.
- **C6:** File-backed artwork is not a new marker source and does not trigger a mode refresh. Kind: invariant. Destination: spec: specs/runtime-map-data/spec.md → Requirement: Last-good data and honest fallback.
- **C7:** No artwork network work at startup without a player action. Kind: invariant. Destination: spec: specs/runtime-map-artwork/spec.md → Requirement: Artwork download starts only with consent.
- **C8:** Local generation identity binds one map's prepared metadata to its file paths; file and bundle path namespaces cannot alias a native resource. Kind: invariant. Destination: ADR 0062.
- **C9:** A verified but older local map is never presented as current or skipped by an explicit install of the current release. Kind: invariant. Destination: spec: specs/prepared-map-packs/spec.md → Requirement: Only the active generation is ever used.
- **C10:** When change 3 removes the committed artwork and source copies, it must switch the release-mode proof and the A2 budget check to the hash-checked pinned-source cache. Kind: deliberate gap. Destination: ADR 0062.
- **C11:** When change 3 removes bundled artwork, map verification in progress and an uninstalled map must say so and link to Settings Maps, not be reported as load errors. Kind: deliberate gap. Destination: ADR 0062.
- **C12:** Cross-window cleanup must respect read leases, including lazy tile reads from a previously selected store generation. Kind: invariant. Destination: ADR 0062.
- **C13:** When change 3 removes artwork, the release bundle keeps the trusted plan inputs (the active manifest with per-tile source paths and hashes, `evidence/sources.json`, the runtime PNG pin table, calibration and interactive metadata), and the art-free bundle check admits them. Kind: deliberate gap. Destination: ADR 0062.
- **C14:** Change 3 cannot assume the CDN still supplies original bytes for drifted pins. Before removing committed originals, it must either preserve a private, hash-checked copy of every original pin for proof and tooling, or run the tooling proofs through D6 against canonical hashes and retain a source that can regenerate the pin table. The choice belongs to change 3. Kind: deliberate gap. Destination: ADR 0062.

## Diagrams (FULL)

### T1: Component graph

```mermaid
flowchart LR
  Shell --> Installer
  Installer --> ReleasePlan
  Installer --> Network
  Installer --> SourceCache
  Installer --> Worker
  Worker --> SourceCache
  Worker --> Staging
  Staging --> Store
  Store --> MapController
  Bundle --> MapController
  MapController --> Renderer
  LiveMarkers --> MapController
```

### T2: Per-map install state

```mermaid
stateDiagram-v2
  [*] --> Queued
  Queued --> Downloading
  Downloading --> Preparing
  Preparing --> Verified
  Verified --> Published
  Downloading --> Failed
  Preparing --> Failed
  Verified --> Failed
  Failed --> Queued: explicit retry
```

Published artwork is independent of the attempted update state: Queued through Failed never revokes a prior valid map.

### T3: Selected-map handoff

```mermaid
sequenceDiagram
  participant Installer
  participant Store
  participant MapController
  participant Renderer
  Installer->>Store: Commit verified map generation
  Store-->>MapController: Immutable map and byte source
  MapController->>Renderer: Decode fenced replacement demand
  Note over MapController,Renderer: Old map and scene remain bound
  Renderer-->>MapController: Replacement scene ready
  MapController->>MapController: Publish metadata and scene together
  MapController->>Renderer: Release old scene and file lease
```

### T4: Input and output authority

```mermaid
flowchart LR
  Release[Release pin index and map metadata] --> Plan
  HTTP[Allowed HTTPS body] --> SourceHash{Matches original SHA-256?}
  SourceHash -->|yes| Cache
  SourceHash -->|SVG mismatch| Reject
  SourceHash -->|PNG mismatch| Decode[Bounded canonical decode]
  Decode --> CanonicalHash{Pixel and canonical file SHA-256 match?}
  Decode -->|invalid| Reject
  CanonicalHash -->|yes| Cache
  CanonicalHash -->|no| Reject
  Plan --> Prepare
  Cache --> Prepare
  Prepare --> OutputCheck{Exact scene and outputs?}
  Release --> OutputCheck
  OutputCheck -->|yes| Commit
  OutputCheck -->|no| Reject
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Reviewed plan: source identities, paths, scene and output oracle | Release build / reviewed committed inputs | App release | New reviewed version; no remote updates | Active v5 metadata, frozen source index, canonical PNG pins, calibration and interactive metadata carried separately from art |
| Per-profile prompt seen | Artwork installer/store via Shell action | Durable | No reset when navigating, restarting or retrying | Profile-local marker published atomically; failed write is reported, not called saved |
| Run and per-map progress | App-scoped artwork installer | In memory; current session | A new consent action starts a new run; completed generations reflect disk at startup and at each install action | Immutable snapshot read by Settings |
| Pinned sources | Source cache under one profile writer | Durable across attempts | Rehash on use against the original or canonical file pin; discard nonmatching bytes and entries outside the current plan; atomically publish verified files | File by lowercase original SHA-256; the computed file hash identifies its representation |
| Candidate | One preparation isolate | One map | Isolate/failure leaves only private scratch, never an active path | Staged verified map record and exact outputs |
| Published generations | Generation store | Durable, per map | Commit a new immutable record; retain the newest two valid generations; clear obsolete staging and prune only when unleased | Per-map generation with commit receipt binding expected hash inventory, version and prepared map record |
| Bound geometry, markers, scene and demand | `MapController` | Current app and viewport | Selection/demand epochs retire stale scene work; marker-only refresh updates its own projection | One effective map/scene epoch; other map updates cannot invalidate it |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Release plan | Incomplete, unsafe, ambiguous, or not current format | Refuse that installation before any request; keep bundle/valid locals | Only with corrected release | Maps status |
| Downloader/cache | Redirect, non-200, over-limit, hash mismatch, abort or invalid file | Stop admitting new work to that batch and let already-admitted requests settle; discard unverified parts and keep verified pins for independent maps. Abort as a group only for a run-wide stop. | Yes, explicit; verified cache persists | Per-map Maps status |
| Worker | Read, decode, normalization, compilation, parity, or write error | Wait for worker exit; remove that staging directory; never commit | Yes, with valid inputs and storage | Per-map Maps status |
| Generation store | Writer contention, I/O error or invalid generation | Contention starts no second run. Incomplete state never outranks a commit. Retain the best source under D2. | Yes, after contention or disk failure is resolved | Maps names install contention; Map reports when no source is usable |
| Scene handoff | Decode/load fails or demand is superseded | Keep the associated last-good scene and metadata for this selection; no restoration of an obsolete selection | Yes, normal scene demand or explicit install/repair | Map and Maps when applicable |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Network | One explicit run, one map in work, up to 4 requests; 8 MiB decoded per body, 128 MiB accepted per run; count decoded chunks once across all requests before accepting them | Abort the offending request and drain its batch without accepting more bytes; use no automatic retries | 30 s per GET covers headers and body; finite release inventory and run-wide 20 minute network/preparation hang guard | More live requests do not start; larger payload fails before it reaches the preparer |
| Plan, in-memory scheduling and receipts | Exact 13 IDs from the release inventory; at most 16,384 logical paths; 64 MiB for the trusted v5 manifest and 16 MiB per other trusted control document. See A2 for measured headroom. | Refuse out-of-range input. Project the trusted plan once per session, queue only the current map's distinct source hashes with a cursor and fixed workers. Do not walk the general profile. | No polling | 10x inventory is a release configuration error, not more work |
| Source cache, scratch, installed disk | 128 MiB verified sources; one scratch map capped at 128 MiB; two committed generations per map after pruning, with current and predecessor sets each capped at 128 MiB across maps; an excess update is refused before replacing anything | Prune stale cache and unleased old generations only; refuse if files cannot be safely pruned or stored | Await owned I/O or abort at the run guard; never publish an interrupted temporary file | Caps prevent repeated installs from growing without bound |
| Worker | One isolated map at a time; hash originals before decode; re-encoded PNGs are decoded only off the UI isolate and only after checking a static 256×256 header and bounded decoded raster size; pass paths and metadata rather than copying all source bodies | Reject bad source or format; only the current map accumulates tile inspections, outputs and scene records | Run guard can end the worker; wait for its exit before cleanup | A map cannot introduce unreviewed dimensions, floors or paths |
| Renderer | Existing 192 MiB native resource LRU (`lib/maps/native_map_scene.dart:14–35`); resource keys include generation and source | Retire obsolete pending demand by epoch; temporary old/new scene handoff uses existing scene leases | No new paint-time polling | Native cache limit unchanged |

## Flow & State Gaps (FULL)

- **Plan and proof.** Build a typed plan from the trusted manifest and its frozen inputs. Require unique source paths, portable relative paths and complete scene references. For an SVG, use `repositoryUrl` if present, otherwise `url`; require the GitHub raw host and the exact `repositoryRevision` path segment. For a PNG, use the indexed tile `url` on `assets.tarkov.dev`. Reject user info, custom ports, queries and fragments. For duplicate SHA-256 pins pick one reviewed carrier deterministically, without alternate requests on failure. Never acquire paths outside the map's input set, including unused historical tiles. Share the existing normalizer, encoder flags, double-compile stability check and PNG alpha inspection. Compare scene fields and exact per-map `artwork/` output paths, including intermediates and tile dependencies, against the release. For each raster tile or transparent witness independently select the exact or canonical output hash from the plan according to the verified input representation. The receipt binds that choice, actual verified hashes and paths to the map record; current-release reads validate them against the plan, not against the receipt alone. Store renderable files and the admitted map record; retain the full verified output identity in the receipt even if intermediates are discarded. Keep offline validation and provenance unchanged.

- **Canonical PNG.** Hash the 262,144 bytes of 256×256 RGBA8 row-major data (top to bottom, left to right, R/G/B/A), with RGB zeroed only where alpha is zero. Reject a non-PNG, malformed image, animation, wrong dimensions or samples that would require lossy conversion; require the exact expanded scanline length for the color type, bit depth and interlace mode, including filter bytes, without buffering excess inflation. Construct a fresh deterministic RGBA8 PNG without ancillary metadata. Require the release-pinned pixel hash and canonical file hash before publishing cache bytes. When deriving the table, an independent decoder must verify that each original and freshly canonicalized file yield the same canonical RGBA8 buffer, including transparent witnesses. Assert that the originals have no color-management payload that would make stripping metadata change display. Commit only the hashes and sizes; no pack format change or repinning from CDN responses.
- **Storage commit.** Keep cache, staging and published paths under the profile's `map-art` root, on one volume and outside game folders. Hold the non-blocking exclusive `install.lock` through each run and cleanup. Flush and close candidate files and their hash-bound receipt before renaming the directory to a fresh published name that cannot replace another generation. Allocate monotonically ordered commit identities under the writer lock. For file reads, take a shared OS lock on a per-generation lease file outside the generation directory before validating its receipt, then hold it as long as a published choice, scene or pending demand can still read the generation. Pruning must take an exclusive, non-blocking lock on the same lease file. If the oldest of two versions cannot be reserved for pruning, do not publish a third. If a post-commit prune fails, retain the new commit and prevent another until cleanup succeeds. Recheck the directory under the lock before reading or pruning. Validate a generation's recorded file hashes before using it. Reject noncanonical paths and links under the profile root. This detects partial writes and corruption, not someone rewriting both files and checksums.
- **Acquisition.** Call the existing bounded response reader with no ETag. Valid cached bytes need no revalidation and `304` cannot fill a cache miss. Extend the shared reader for cancellation, aggregate chunk accounting and artwork-specific headers (`User-Agent: Targrid/1`, `Accept: image/png` or `image/svg+xml`, `Accept-Encoding: identity`); catalog behavior is unchanged. Check the original file pin first, sending only PNG file mismatches to canonical admission. Do not read from cache temporary names. On map-specific failure, admit no more requests for that map. Let other admitted requests settle so their hash results are available to later maps. Remember failed pins for the run, and advance to independent maps without retrying those pins. The run-wide conditions in D3 abort and drain all remaining work.
- **App integration.** Start against bundle metadata and no new artwork requests. Verify local candidates off the UI isolate and resolve each map under D2. Route native asset reads by immutable generation path, not through the currently selected release. A visible map keeps its scene and geometry until a fenced replacement demand matches the live map, floor, transform and viewport. Preserve pin coordinates, view, floor and filters where compatible. A changed frame uses the existing fit/default semantics. Unselected map updates change availability only. Artwork publication does not call the mode-refresh entry point. Identical marker bindings keep marker inventory and status. A changed binding re-derives from stored mode bodies without another GET and fences in-flight normalization by binding identity. Do not mask an artwork load failure with cached markers. Update the X12 Settings table in `DESIGN.md` to reflect Maps; use existing rows, dialogue, text and banner patterns.
- **Shutdown and retry.** Closing Targrid aborts HTTP and stops new work. Drain it before releasing dependencies. Interrupt an active worker if needed and wait for exit before deleting its directory. A started filesystem commit is allowed to settle. Restart sees only completed commits. Retry skips only current verified installed maps, even if an older map or the bundle is usable. It can reuse any checked source hash from a previous attempt.
- **AOT qualification.** A qualification-tagged test builds a small Dart AOT executable. It builds the production plan from the bundled trusted inputs, seeds a temporary hash-addressed source cache with fixture bytes only for hashes named in that plan, and runs the production install pipeline with an HTTP client that fails every request. Fixture bytes may come from `FrozenInputs.fromGeneration`'s original PNG carriers and alpha witnesses, never compiled vectors. The worker's source reader refuses any path absent from its map's plan. The test asserts zero requests and the A2 planned path and hash counts, and compares independent committed manifest paths and SHA-256 values with regenerated files for every map. An offline fake-HTTP pass uses fixtures made by an encoder independent of the canonicalizer, for both drawn tiles and transparent witnesses. It asserts exact canonical output hashes, unchanged scene and paths, and no deviation in remaining outputs. Run both in the existing qualification tier; no new CI workflow. Use process exits, not timing assertions; one generous outer hang guard. Local app visual verification is offline only and subject to the game-closed rule.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Release-authored acquisition plan and exact output oracle | Yes | A successful HTTP transfer or syntactically valid SVG does not prove reviewed artwork; an irreversible active write would carry the wrong scene | A future reviewed release format that expresses the same pins without duplicate data |
| Content-addressed source cache and generation receipts | Yes | Avoid re-fetching identical raster sources and prevent partial or corrupt active maps after exit | None while retry and last-good behavior remain required |
| Alternate upstream, live source discovery, per-source ETag sidecar | No | The pinned content cache is authoritative; fallback would make new requests or turn upstream changes into silent drift | A versioned, reviewed source policy amendment |
| Background first-run download, polling and queued retries | No | Consent is required and a failed network run can be retried explicitly | Owner-approved change to consent |
| New UI tokens or separate progress window | No | Existing Ember action, banner and row patterns cover consent, failure and per-map progress | UI design worker and owner approve a design-system change |
| Local worker process / a second compiler | No | Pure Dart preparation can run in a disposable isolate; shared calls retain tool parity | Demonstrated native or sandbox need not served by an isolate |
| Automatic filesystem rename retry | No | A failed rename cannot replace a usable generation, and retry in Maps reuses cached sources. | Repeated, measured interference on Windows that a narrowly scoped retry would fix |

## Risks / Trade-offs

- Mutable URLs may re-encode or actually redraw a tile. D6 admits only exact canonical equivalence. Check availability under A1; keep verified fallback when present, and do not refresh reviewed content to make installation pass.
- A pointer-only store cannot prove scene completeness. Commit only from the verified staging closure and check the on-disk receipt and file hashes before using a local map.
- A reused cache key or late mode-normalization result could mix generations. Fence on actual generation/marker binding and keep resource keys tied to their immutable source.
- Large committed fixtures need real compilation, so keep the all-map executable in qualification. Fake HTTP and temporary small fixtures cover failure/ordering in the fast suite.

## ADRs

- **In force, constraining this change:** ADR-0002 (composition and fences), ADR-0004 (isolates), ADR-0005 (native prepared maps), ADR-0033 (reproduction and codec), ADR-0035 (marker-only runtime refresh), ADR-0036 and ADR-0050 (label and extent authority), ADR-0052 (floor order), ADR-0054 (profile), ADR-0061 (shared bounded body acquisition).
- **To record during apply:** ADR-0062, runtime installation of release-pinned map artwork. Partly supersedes ADR-0005's offline-only artwork preparation and bundled-only trust statements, ADR-0033's active-bundle-only runtime selection, and ADR-0035's prohibition on runtime artwork acquisition and exclusive bundled artwork source. It also amends ADR-0036's bundled-only assumption (consequences), and ADR-0050's active-only/no-fallback/no-second-reader statements. Keep their label ownership, extent and format rules. Update `openspec/architecture.md`'s in-force index, component graph/table, active generation ownership and pack/artwork contract, and failure/bounds sections. Do not edit the accepted records.

## Open Questions

None. Check A1 before shipping. The A2 fixture test keeps the bounds tied to the measured source and output sizes.
