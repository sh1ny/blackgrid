# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Tool reconstruction (`tool/maps/pack.dart:2507–2516`), runtime downloader (`lib/maps/runtime_artwork_download.dart:57–68`), CI (`.github/workflows/gates.yml:80–106`), and the bundle gate (`tool/vision/check_bundle.dart:419–451`) gain directed dependencies on the downloaded pack contract. |
| T2 State | Yes | `verifyCommittedGeneration` currently verifies every `outputs` file on disk (`tool/maps/pack.dart:1833–1845`); the new committed directory is metadata-only and a separate verified source cache persists. |
| T3 Concurrency | Yes | The shared downloader accepts four concurrent requests (`lib/maps/runtime_artwork_download.dart:57–68`) and app startup resolves local maps asynchronously (`lib/application/runtime_map_artwork_controller.dart:70–87`). |
| T4 Boundaries | Yes | The content id and generation files are checked together (`tool/maps/pack.dart:1833–1845`); pin sidecar and artwork carriage change. |
| T5 Volume | Yes | The runtime plan projects 7,434 paths across 1,186 hashes (`test/maps/runtime_artwork_plan_test.dart:21–25`); the source cache must not grow with generations. |
| T6 Risk | Yes | Presently artwork staging derives new tile hashes directly from HTTP bytes (`tool/maps/pack.dart:3572–3588`). That cannot be an admission path under the reviewed-pixel requirement. |

TIER: FULL

## Context

- M12 exit criteria and sequencing: `openspec/roadmap.md:17–38`. Prior change's production audit accepted 1,068 exact files and 118 authorized PNG encodings (`openspec/changes/archive/2026-12-03-add-runtime-map-art/evidence/verification.md:3–13`). Its independent pin proof included all three transparent witnesses (`openspec/changes/archive/2026-12-03-add-runtime-map-art/evidence/source-audit.md:13–19`).
- Current `FrozenInputs.fromGeneration` reconstructs original PNGs from prepared outputs and witnesses and reads original SVG evidence directly (`tool/maps/pack.dart:140–186`). `rebuildCandidate` passes the hash of the read bytes as the source identity, materializes outputs, and validates the whole candidate (`tool/maps/pack.dart:951–957,989–1021`). The shared artwork preparer already separates the caller-provided original hash from PNG bytes in tile records and witness names (`lib/maps/artwork_prepare.dart:338–369`); the app uses that distinction when reading canonical cache bytes and checking output hashes (`lib/maps/runtime_artwork_prepare.dart:44–63,130–146`).
- The current pin table names a specific active version (`tool/maps/runtime_png_pins.dart:20–35,56–60`) and is read from the top-level maps directory (`lib/maps/runtime_artwork_plan.dart:10–11,170–180`). The active pointer is written after validating and renaming an immutable directory (`tool/maps/pack.dart:1753–1808`). Asset declarations currently derive from the complete output paths (`tool/maps/pack.dart:1728–1750`) and include art directories (`pubspec.yaml:56–65`).
- Profile cache verification and writes are embedded in profile generation accounting (`lib/maps/runtime_artwork_store.dart:298–324,349–393`). The downloader already takes verified-cache and save callbacks (`lib/maps/runtime_artwork_install.dart:110–124`); sharing the cache module does not require the repo to create profile generation directories.
- `stageArtworkRefresh` verifies baseline metadata, then constructs a new raw input index and rebuilds before returning a candidate (`tool/maps/pack.dart:3420–3439,3502–3526,3592–3616`). The CLI fetch currently uses a generic `Accept` (`tool/maps/prepare.dart:307–330`). Reuse staged publication rather than allowing staging to move the active pointer.
- The controller presently defaults to `bundled` when metadata names the map and passes that flag to the store (`lib/application/runtime_map_artwork_controller.dart:60–81,170–205`). The Map controller loads an inventory before requesting its scene and supports a fenced replacement without rebinding a different selection (`lib/application/map_controller.dart:191–213,217–270`). Bundle assembly and packaging already invoke the offline integrity check (ADR-0025); use that check, not a second release-only packaging rule.

## Decisions

### D1. Reproduce the authorized source representation, not an unavailable HTTP encoding

- Choice: Keep the current original and canonical pixel pins. Repo and app share the same bounded downloader, content-addressed cache admission and verified source reader. The repo proves that exact inputs reproduce exact output hashes and canonical inputs reproduce only their associated pinned canonical tile/witness hashes. Keep the all-original AOT evidence in the change 2 archive. Check and qualification re-encode every pinned PNG, even from a warm canonical cache. A separately reviewed encoder migration may use any admitted representation of the unchanged pixel pin to re-derive only the canonical file pin, with independent decode proof. Ordinary commands never repin. Ongoing AOT reads the verified cache without network, then proves selected independently re-encoded drawn and transparent fixtures.
- Rejected: Make CI depend on a permanent private archive of exact originals or use a different downloader and verifier in tools. Some original encodings are unavailable from their pinned carrier; an Actions cache is neither private storage nor authority.
- Reversal cost: high; the cache and proof define release admission.
- Important: yes — shared trust interface.
- Chosen by: user (owner approval relayed through Orca).

### D2. Bind the PNG sidecar to the art-free metadata generation without changing local format

- Choice: Add an explicit downloaded-art marker. Treat `outputs` as the complete reviewed output oracle, but publish only explicitly allowed non-art controls. Carry the PNG sidecar under the generation and include its file hash in `outputs`; remove its old back-reference to the generation id so the manifest can bind it without a cycle. Keep the original hashes, preparation v5, codec rules and local receipt format. Generate Flutter declarations only from carried control files; `bundle:check` verifies the exact control inventory and rejects extra drawing files.
- Rejected: Bump preparation version and force valid local maps to be reinstalled, or keep the sidecar mutable at the root and risk mixing versions during promotion. The artwork algorithm and prepared map record are not changing.
- Reversal cost: high; both writers and bundle/control readers depend on this format.
- Important: yes — persistent format and distribution.
- Chosen by: user (owner approval relayed through Orca).

### D3. Stage and publish from independently reviewed pins

- Choice: Keep explicit stage and publish. The default stages the active pinned artwork and can refresh separately reviewed non-art evidence without changing the six frozen runtime-marker inputs. An explicit reviewed replacement may replace source records and PNG pins before downloading; a new original/pixel pin requires separately reviewed exact originals. Publish re-derives the complete candidate in scratch from the verified active plan and any independently reviewed replacements, verifies exact staged controls and output oracle, then publishes those exact staged controls. Candidate-supplied pins, caches and receipts do not authorize a replacement.
- Rejected: Retire refresh's reviewed replacement path, or keep calculating a new pin from whatever the mutable CDN returns. The former loses a maintenance workflow; the latter admits unreviewed content.
- Reversal cost: medium; refresh and its review inputs share authorship and validation.
- Important: yes — publication trust and operator workflow.
- Chosen by: user (owner approval relayed through Orca).

### D4. Metadata does not count as artwork

- Choice: Remove bundled artwork from source selection, keeping verified current then labelled earlier local. The artwork controller owns per-map pending verification, not-downloaded and failed state; MapController may make a scene demand only for a bound leased local generation, ignoring metadata-only records for native reads. While no verified generation is bound, the Map view shows the artwork controller's status and offers Maps in Settings. Preserve consent, marker refresh independence and atomic scene handoff.
- Rejected: Feed bundle paths to the scene and interpret asset-not-found as download state. That would conflate an expected clean profile with corruption and issue failed artwork reads.
- Reversal cost: medium; user-visible fallback and startup.
- Important: yes — changes behavior players see.
- Chosen by: user (approved scope and carry-over from change 2).

### D5. Future incompatible formats need a separate owner decision

- Choice: A future vector codec or preparation version that would make existing offline map files unreadable requires a separately approved change and a plan for offline players before shipping. This change keeps v5, accepts compatible local receipts and adds no compatibility reader.
- Rejected: Ship a second renderer or allow an incompatible version to land as a routine dependency regeneration. The former expands this release and the latter can strand offline players.
- Reversal cost: medium; a released format without a compatible reader requires reinstalling art.
- Important: yes — release and local data compatibility.
- Chosen by: user (owner approval relayed through Orca).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Art-free tree and releases, owner retains purge and release | Compatibility art bundle or history rewrite now | High | Yes | User |
| D1 | Source proof | Shared verified cache, warm encoder proof and reviewed pixel-pinned encoder migration | Private originals as an ongoing CI dependency | High | Yes | User |
| D2 | Pack format | Content-addressed art-free metadata with unchanged v5 artwork format | Force local reinstall or keep an unbound sidecar | High | Yes | User |
| D3 | Refresh | Stage active or separately reviewed pins; publish only after independent re-derivation | Delete the replacement path, re-pin CDN output or trust the candidate's own claims | Medium | Yes | User |
| D4 | Runtime selection | Verified current, then verified earlier local | Treat missing bundle files as UI control flow | Medium | Yes | User |
| D5 | Incompatible formats | Separate owner-approved change with offline-player plan | Second reader now or routine incompatible regeneration | Medium | Yes | User |

## Assumptions

- A1: The same reviewed carriers still have acceptable responses on a cold CI runner. The last production audit proved availability at its run, not indefinitely. A cold `maps:check` must surface true mismatches without updating pins or skipping the map; warm verified cache is usable without HTTP. D1 and qualification depend on this.
- A2: No release-only drawing format is needed beyond the existing project-owned marker vectors and app logo. The first release bundle check verifies the actual installed inventory before the build OK gate; if a legitimate asset is missing from this description, keep its existing dedicated integrity check and document the exception, not a directory-wide wildcard. D2 applies.

## Carried constraints

- C1: Source, rendering and witness hashes belong to the approved plan, not to the cache or the latest HTTP encoding. Kind: invariant. Destination: spec: specs/prepared-map-packs/spec.md → Requirement: Repository commands use the same pinned artwork admission as the app.
- C2: Cache may serve authorized canonical bytes only for the associated PNG input; SVG and compiled vector admission stay exact. Kind: invariant. Destination: ADR 0063.
- C3: The source cache is separate from tracked files, app storage and release payloads. An Actions cache is only a disposable optimization. Kind: invariant. Destination: ADR 0063.
- C4: A metadata-only refresh preserves both original and canonical pins, and only its six marker inputs plus derived bindings change. Kind: invariant. Destination: spec: specs/prepared-map-packs/spec.md → Requirement: Metadata-only refresh preserves prepared artwork and calibration.
- C5: Only an already verified local generation may draw a map. Marker fallback does not imply artwork availability. Kind: invariant. Destination: spec: specs/runtime-map-data/spec.md → Requirement: Last-good data and honest fallback.
- C6: This PR neither purges history nor starts a release, and clean-profile owner verification is not agent evidence. Kind: deliberate gap. Destination: ADR 0063.
- C7: A separately reviewed replacement must exist before staging can admit new visible pixels; publication re-derives from the same independent authority and publishes the exact staged controls only on a match. Kind: invariant. Destination: spec: specs/prepared-map-packs/spec.md → Requirement: Explicit publication uses the staged candidate.
- C8: Recheck the canonical encoder even on cache hits. Re-deriving a canonical file pin from an admitted representation requires a separately reviewed encoder migration and independent proof of the unchanged pixels. Kind: invariant. Destination: spec: specs/prepared-map-packs/spec.md → Requirement: Warm validation proves the canonical PNG encoder.
- C9: A future incompatible codec or preparation version needs a separately approved change and an offline-player plan; there is no compatibility reader in this PR. Kind: invariant. Destination: ADR 0063.
- C10: Treat a missing source cache in hosted qualification as a gate failure, not a skip. Kind: invariant. Destination: ADR 0063.

## Diagrams (FULL)

### T1: Map bytes and control data

```mermaid
flowchart LR
  Pack[Art-free active pack] --> VerifyPlan[Reviewed plan]
  VerifyPlan --> Tool[Map commands]
  VerifyPlan --> App[Explicit app install]
  Tool --> Shared[Shared source admission]
  App --> Shared
  Shared --> Carrier[Approved HTTPS carriers]
  Shared --> RepoCache[Repo or Actions cache]
  Shared --> AppCache[Profile cache]
  RepoCache --> Check[Reproduce and verify]
  AppCache --> Profile[Verified local maps]
  Pack --> Release[Release bundle gate]
```

### T2: Source-cache entry

```mermaid
stateDiagram-v2
  [*] --> Missing
  Missing --> Verifying: approved response
  Verifying --> Verified: exact original or admitted canonical file
  Verifying --> Missing: refusal or cancellation
  Verified --> Verified: safe read and matching hash
  Verified --> Missing: corruption or pruned pin
```

### T3: Selected-map startup

```mermaid
sequenceDiagram
  participant UI as Map view
  participant C as Artwork controller
  participant S as Local store
  UI->>C: Show selected map availability
  C->>S: Resolve verified local generation
  alt Verified local generation
    S-->>C: Leased map
    C-->>UI: Publish when scene can bind
  else No usable local generation
    S-->>C: Unavailable
    C-->>UI: Offer Maps in Settings
  end
```

### T4: Reproduction proof and publication

```mermaid
flowchart TD
  Inputs[Source records and pins] --> Admitted[Exact source or canonical PNG]
  Admitted --> Scratch[Prepare with original source identities]
  Scratch --> Verify{Check scene, metadata and output closure}
  Verify -->|match| Manifest[Control files and immutable original hashes]
  Verify -->|mismatch| Refuse[Report path; leave active pack untouched]
  Manifest --> Promote[Explicit publication or default rebuild]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authority |
|---|---|---|---|---|
| Active pointer and metadata generation | Existing serialized pack publisher; no runtime writer | Repository and release | Rename complete generation and pointer; rewrite asset list and prune using existing transaction | Hashed manifest, exact control closure and reviewed original/canonical artwork pins |
| Repository source cache | One command writer per cache root; qualification is a reader | Local checkout or disposable Actions cache | Check no-follow and bounds, rehash; retain active pins plus any separately reviewed replacement pins involved in the operation; atomic temp rename | Verified active source plan and explicit reviewed replacements, never the key or restored archive |
| Candidate controls and scratch art | One foreground map command | Private staging; validated art-free candidate until explicit publication | Delete ordinary scratch, retain a named failed rebuild directory under ignored scratch when preparation began; only proven controls can publish | Independently verified active inputs or separately reviewed replacement source records |
| Profile and scene | Profile writer owns files and leases; artwork controller owns availability and retained generations; MapController owns the bound scene and local source eligibility | Durable profile plus current scene demand | Local verification and replacement retain existing ownership/scene fences and never treat metadata paths as available assets | Verified local receipts and leased output bytes |
| Bundle art-free verdict | Offline release checker | One report | Recheck every release/package build; no HTTP | Reviewed control files and actual bundle filesystem |

## Failure & Visibility (FULL)

| Operation | Failure or interruption | Recovery / retry | Visible to |
|---|---|---|---|
| Active read | Invalid pointer, control-file closure, source index or sidecar binding | Fail before transport; restore correct generation rather than reading another bundle | Tool exit and genuine app metadata error |
| Cache and acquisition | Cache miss/damage, unavailable host, over-limit, redirect or unpinned pixels | A miss may fetch once; never publish refused bytes. Keep prior verified entries; retry is explicit. On a cold hosted run that fails before cache save, a rerun with no fallback available must fetch all required pins again. | Command and CI name the affected path; existing app Maps status retained |
| Preparation and comparison | Incomplete closure, changed scene or incompatible compiler | Check discards scratch and fails with per-map report; a failed rebuild may retain its named ignored scratch and partial outputs for inspection but they cannot be promoted. No active write before validation | Operator, CI |
| Publication | Stage tampered with, re-derivation disagrees, pointer/asset/prune fails or leaves interrupted staging | Recheck baseline and compare exact staged controls and oracle with independent re-derivation before active writes. Match only a sealed copy of the exact checked controls at rename; fail on a replaced input. Existing transaction reports completed phase; subsequent writers refuse leftovers | Operator |
| Scene/open | Missing or corrupt local map, newer map cannot bind, or earlier download stopped | Keep the prior verified scene where possible; otherwise show unavailable. Explicit retry in Settings. Earlier compatible map remains labelled | Player |
| Release gate | Unexpected art or missing/mismatched control | Fail non-zero naming the path. Do not mask stale build artifacts by deleting from inside the checker | CI, release builder, packager |

## Resource Bounds (FULL)

| Flow | Bound | At the bound / timeout | 10x / 100x |
|---|---|---|---|
| Plan and transport | Reuse app's 13-map plan/path limits, 8 MiB decoded per response, 128 MiB downloaded per run, four GETs, 30 s per request and no retries; command acquisition uses the same run-wide hang guard | Cancel and settle admitted transport; a hit consumes no network allowance | Reject oversized plan/body/run; no speculative fetch |
| Source cache, preparation | Same 128 MiB cache and per-map scratch cap as app; process by map, memoize verified input identity/inspection where needed, do not enumerate unrelated repository paths | Prune only outside the required union under writer lock; if both pin sets cannot fit, refuse without deleting active sources. Keep independent all-map output and size proof at qualification | Capacity and inventory checks reject growth before publication |
| Bundle verification | Enumerate the actual bundle once; bounded plan and hash reads; compare existing reviewed marker/logo assets through their dedicated checks | Reject unrecognized map controls or drawing assets with the path. Do not decode or render files to classify them | No decode work scales with arbitrary art size; CI's existing job limit bounds filesystem work |
| Runtime/UI | Keep existing profile locks and read leases and existing async scene fences | No new network, polling or automatic recovery in startup; explicit action owns a run | Local bounds unchanged |

## Flow & State Gaps (FULL)

- **Pack storage.** Preserve reviewed `outputs` path/hash entries, including source evidence SVGs, compiler intermediates, `.vec` files and empty tile witnesses, even though no drawing path is carried. Partition them using a shared allowlist that a manifest cannot extend: active pointer, manifest, attribution notice, frozen terms, source index, PNG pins, calibration, frozen interactive metadata and the six frozen marker data inputs. Use exact Flutter file declarations so dropping an image into a listed directory cannot add it. Runtime plan readers and tool verification require the sidecar to be bound by the content-addressed manifest. Preserve v5 map records, labels, attribution, floor extents, source URLs and hashes. The pack's art disposition is not a profile receipt format change.
- **Cache seam.** Extract the profile-independent shared source directory, pinned representation checks, read bounds and atomic writes from the app. Tools use the existing downloader and carrier selector; neither `FrozenInputs` nor cache scripts implement separate admission. Revalidate on read before preparing; pass its original hash alongside actual admitted bytes. Store one representation under the original SHA-256, with no mutable lookup or remote pins. Do not write to the profile from tools. CI restores only the approved source directory under `.dart_tool`. Use a schema-versioned key suffix based on the exact frozen source index and bound PNG sidecar hashes, with a restore prefix for the same cache schema so a marker-only update need not cold-fetch artwork. Rehash every used restored entry and prune to the active plan before use; no fallback key grants authority. Save from the default-branch CI job after successful validation of the requested closure; PR and tag jobs can restore but not publish it. Qualification consumes this cache without network and fails when it is absent or unusable; no allowlist skip. Tool staging and publish retain the union of active inputs and that stage's separately reviewed replacement pins under the cache writer lock. Ordinary active-pack calls must not switch to a pending replacement plan. An offline run uses only cache; an agent checks the workstation gaming gate before any local download or heavy work and uses hosted CI when blocked. Fast tests use synthetic sources with injected fakes and never require the production cache or upstream availability.
- **Proof versus promotion.** Prepare from cached sources in a private location. Keep actual file digests separate from reviewed original identities: for each PNG the digest must match the bytes actually delivered by the shared source reader; record canonical substitution only for those inputs. Raster source/path/alpha relations are still re-derived. Capture metadata results, exact vector output hashes (after double compilation and header check) and complete inventory; compare the canonicalized *manifest* ignoring only toolchain provenance, not artwork metadata. `maps:rebuild` may record a different deterministically rebuilt vector hash when the toolchain changes output, with the established changed-map report. It may never change a source pin just because cached bytes differ, or let canonical encoding alone change output pins. Check/report exact and canonical input counts; report byte identity only when it was actually proved. Six-source metadata replacement and reviewed floor permutation retain their own preservation comparisons over the same original hash inventory. Old materialized private/raw candidates can still exercise normalize/compile/validate; no raw or self-authored source index may bypass the independent proof into an active pack.
- **Staging replacement.** Independently prepared, repository-reviewed replacement records name each new source path, its carrier, original hash and canonical PNG pin where applicable. Use the same reviewed configuration and active index to construct the staging plan; derive the entire artwork input closure from reconciled calibration and reviewed metadata before the first artwork request. Seed paths from active pins and overlay only those explicit records; never read authority from a staged manifest or remote index. New PNG pins are derived by `tool/maps/runtime_png_pins.dart` from explicitly supplied separately reviewed originals checked against the reviewed source hash. The utility writes versioned pin rows without `pack`, plus temporary canonical PNGs for independent pixel proof, never the active generation or pubspec. The staged emitter places the resulting sidecar inside the generation and hashes it in `outputs`. Only an explicitly reviewed encoder migration may use an existing admitted representation instead of an original, and it may change only the canonical file pin (and its encoded length). Use the shared fixed header and bounded artwork acquire path. Non-art terms and interactive metadata still require their reviewed exact locks. An unindexed required path or unused replacement is an error. Publish re-derives into private scratch from the verified active baseline plus the same independent reviewed records and exact non-art inputs. It compares all staged control bytes and the complete reviewed output oracle, rejecting even self-consistent changes. If the baseline, inputs or toolchain have changed since staging and any compared bytes differ, restage; never edit a stage to force a match. Publish copies only the verified staged controls into the transaction's immutable generation, and verifies the copy against the proof before switching the pointer. The check, rebuild and metadata-only paths ignore pending replacement records.
- **Bundle checks.** Byte-compare required bundle controls with the repository's verified active generation, not with the bundle's own self-described pointer. Refuse extra files or links, including inactive versions, under the map asset root. On the full bundle walk reject PNG, SVG and vector artwork outside that root unless it is a named existing project-owned asset validated by the checker. Identify misplaced drawing files by their supported suffix and recognizable payload signature as well as by the map inventory. This is a packaging guard, not a detector for arbitrarily hidden data. Keep the existing separate OCR templates and provenance notices. Run the positive check on the real Release bundle and a negative fixture with each map-art form; include a copied art file outside `assets/maps` and missing/altered controls.
- **No-bundle startup.** Map metadata stays available for selection and marker facts. While the artwork controller verifies local candidates, it publishes per-map pending status; when no local generation exists or verification/installation fails it reports that outcome, and the Map offers Maps in Settings. The Map controller binds scene eligibility only to a currently retained local generation, including after selection changes. Remove bundled identity from replacement and source reaping; a stale scene never turns metadata-only records into scene demand. The clean-profile host-naming dialog and no HTTP before consent are unchanged. Keep a bound local scene during replacement, and retain scene/cache identity, prior calibration and leases until handoff. Marker refresh does not start when artwork switches.
- **Release-mode evidence and encoder proof.** AOT opens only the action/repo cache's verified pins and refuses all HTTP for its baseline pass. Its expected output calculation starts from the committed hash inventory and accounts only for observed canonical sources. A second pass selects a drawn tile and transparent witness, independently encodes the reviewed pixels (with independent alpha-zero normalization where needed), induces fake HTTP for those pins only and asserts unchanged scene, paths, and other outputs. `maps:check` and release-mode qualification regenerate canonical bytes of every distinct pinned PNG using the shared encoder and compare both the pixel and file pins even when cache bytes were already canonical. Record `archive` and the Dart SDK alongside the existing resolved toolchain libraries, not as exact-version gates. Retain the A2 exact-original size evidence from change 2 and verify actual cached lengths, canonical pin lengths and worst authorized mixtures. Keep designated synthetic negative fixtures fast and gate full production compilation under qualification.
- **Encoder failure routing.** `tool/maps/pack.dart`'s `checkActive` failure path distinguishes a mismatch from re-encoding an admitted PNG from preparation changes that rebuild can fix. It names the offending source pins and points to the reviewed encoder migration, not `mise run maps:rebuild`. During apply update both that diagnostic and `packReproducedLine` for representation-specific errors and success. `AGENTS.md`'s toolchain update instructions must route this failure (including after a Flutter or SDK change) to a reviewed migration: stop; do not rebuild or accept the bytes. A repo check may still direct vector/compiler preparation changes to the ordinary rebuild.
- **Operator and player documentation.** Update `README.md`'s Map overview, build commands and Map pack preparation sections and `THIRD_PARTY_NOTICES.md`'s map artwork section. Check both name the player download, the hosts and art-free releases, preserve attribution and do not claim a shipped source copy. Update `AGENTS.md`'s map toolchain upgrade guidance with `archive`, the Dart SDK, gaming/cache requirements and the separate approval rule for incompatible format changes. Update `mise.toml`'s `maps:check`, `maps:rebuild` and `maps:artwork:refresh` descriptions and `packReproducedLine` in `tool/maps/pack.dart` for conditional network and representation-specific success; preserve the exact-byte message only for a genuinely exact run.
- **Repository artwork inventory.** In addition to pack sources, intermediates, vectors, tiles and witnesses, remove `docs/screenshots/map.png`, `docs/vision/mapscreen.png`, all five `docs/qualification/m3/*.png` Map artwork screenshots, and the nine `01-map-default.png` through `08-map-rail-saved-file-inputs.png` and `17-map-narrow-960.png` Map captures in `.impeccable/review/current/`. Remove or update current references in the README's opening screenshot, `PRODUCT.md`'s evidence list and the screenshot provenance records. Leave source-free historical text and art-free captures intact (for example the synthetic floor-rail image and the isolated change 2 dialog and Settings crops). Review the tracked image/vector inventory outside `assets/maps/` against retained app and marker icons, project-authored design candidates, synthetic fixtures and images that do not show map art; remove any other confirmed copy and check no known art-rendering file remains. Record the paths deleted by this PR as input to the owner-led post-merge purge plan described in `openspec/roadmap.md:38`. Do not write or run that plan here.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why / evidence that would change the call |
|---|---|---|
| Shared admission and cache module | Yes | Two production consumers must apply identical representation semantics; separate verification can drift. |
| Candidate output oracle separate from staged bytes | Yes | Without it canonical cache encodings would mutate original pins, or a cache hit could silently widen what can publish. |
| Independent staged re-derivation before publication | Yes | Without it self-consistent changes to stage fields can approve their own artwork. Compare exact staged controls and publish the checked copy only. |
| Warm canonical encoder check | Yes | A verified canonical cache entry otherwise masks encoder changes and can't prove a cold install. |
| Fetch-on-miss and Actions cache | Yes | Cold CI no longer has source bytes in Git; rehash prevents poisoned/stale cache from admitting artwork. |
| Whole-release drawing inventory plus exact control comparison | Yes | An asset declaration change or a stale build can reinsert artwork without touching the map source cache. |
| Private archive required for ongoing proof | No | The archived original proof covers this release and later encoder-only migrations can use authorized representations whose unchanged pixels verify independently. New artwork still requires a reviewed original. |
| Release-history rewrite or installer cleanup of previous versions | No | This change governs new release contents; the owner handles history separately. No action on existing installations beyond ignoring bundled paths. |
| Background app acquisition or unified artwork/marker refresh | No | Player consent and independent refresh are existing boundaries. |

## Risks / Trade-offs

- An upstream carrier can disappear or now return unreviewed pixels. Cold CI fails closed; only an explicit reviewed replacement can restore availability. No alternate host is looked up.
- A byte-equivalent PNG representation can vary between cold runners. Check the actual representation against the committed oracle, not the cache's presence or a newly observed hash, and keep the original and canonical dispositions distinct in evidence.
- A pin-table placement error can pass an artwork-free check but break first run. Verify exact download controls in the actual bundle and prove the release-mode path uses them.
- Promotion deals with much less tracked data but still crosses filesystem and pubspec boundaries. Keep the existing interrupted-promotion refusal, staged visibility and ownership rather than introducing a second publisher.

## ADRs

- In force: ADR-0024 (hosted gates), ADR-0025 (build and packaging check), ADR-0033 (provenance and reproductive checks), ADR-0034 and ADR-0035 (frozen and live marker updates), ADR-0036 and ADR-0050 (labels and extents), ADR-0061 (bounded HTTP), ADR-0062 (artwork admission, local generation leases and publication).
- During apply: ADR-0063 records the art-free pack, shared pinned cache, release gate and local-only artwork selection. Amend ADR-0024's cache/gate list, ADR-0025's distributable contents, ADR-0033's self-contained input and output-file closure, ADR-0034's preservation from bytes to original and canonical pins, and ADR-0062's bundle precedence, sidecar location, qualification inputs and future pin derivation. Carry the requirement for owner approval and a plan for offline players before an incompatible format change. Leave accepted ADRs unchanged; update the architecture index and affected contracts.

## Open Questions

None. Cold-host availability and the produced bundle inventory are verification findings, not authorization to change scope.