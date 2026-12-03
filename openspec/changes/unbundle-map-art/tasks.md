# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| prepared-map-packs / Art-free active pack | Art-free generation | `test/maps/downloaded_pack_test.dart` | promotes only controls without changing artwork pins | red |
| prepared-map-packs / Art-free active pack | An unexpected file or unbound pin is present | `test/maps/downloaded_pack_test.dart` | rejects extraneous files and a missing or unbound pin table | red |
| prepared-map-packs / Shared pinned admission | Verified cache hit | `test/maps/downloaded_pack_test.dart` | checks a mixed source cache without requesting bytes | red |
| prepared-map-packs / Shared pinned admission | Cold or damaged cache | `test/maps/downloaded_pack_test.dart` | refetches only missing or damaged entries and refuses unapproved responses | red |
| prepared-map-packs / Warm canonical encoder | Cached representations still canonicalize identically | `test/maps/downloaded_pack_test.dart` | checks a mixed source cache without requesting bytes | red |
| prepared-map-packs / Warm canonical encoder | The encoder changes canonical bytes | `test/maps/downloaded_pack_test.dart` | warm cache cannot mask canonical encoder drift | red |
| prepared-map-packs / Warm canonical encoder | An encoder migration retains reviewed pixels | `test/maps/downloaded_pack_test.dart` | encoder-only migration keeps original and independently decoded pixel pins | red |
| prepared-map-packs / Verified local artwork only | Active metadata loads on an empty profile | `test/ui/runtime_artwork_settings_test.dart` | clean profile offers download without a bundled asset read | red |
| prepared-map-packs / Verified local artwork only | Local artwork is installed for some maps | `test/ui/runtime_artwork_settings_test.dart` | draws one installed map while another remains unavailable | red |
| prepared-map-packs / Verified local artwork only | A local map installed from canonical PNGs is current | `test/maps/runtime_artwork_store_test.dart` | a canonical receipt is current only when its files use the stated representation | green |
| prepared-map-packs / Verified local artwork only | The newest local artwork is unusable | `test/maps/runtime_artwork_store_test.dart` | ignores staging and selects the newest usable local generation | red |
| prepared-map-packs / Verified local artwork only | An older installed map remains available | `test/maps/runtime_artwork_install_test.dart` | publishes Factory before Customs finishes and preserves an interrupted earlier Customs on restart | green |
| prepared-map-packs / Verified local artwork only | Active generation is broken | `test/maps/map_controller_test.dart` | broken active pack surfaces as the map load error | green |
| prepared-map-packs / Verified local artwork only | Older preparation version | `test/maps/downloaded_pack_test.dart`, `test/maps/runtime_artwork_store_test.dart` | downloaded pack rejects an unsupported preparation version; a validly sealed receipt cannot opt into an unsupported preparation format | red |
| prepared-map-packs / Vector recompilation | Unmodified pack | `test/maps/active_pack_vectors_test.dart` | every pinned vector recompiles, decodes and matches the format | red |
| prepared-map-packs / Vector recompilation | Substituted payload | `test/maps/downloaded_pack_test.dart` | names a vector output whose pin does not match recompilation | red |
| prepared-map-packs / Reproducibility check | Toolchain update with identical output | `test/maps/downloaded_pack_test.dart` | checks a mixed source cache without requesting bytes | red |
| prepared-map-packs / Reproducibility check | Toolchain update that changes output | `test/maps/downloaded_pack_test.dart` | reports changed compiler bytes without changing the active pointer | red |
| prepared-map-packs / Reproducibility check | A needed input is not carried | `test/maps/downloaded_pack_test.dart` | refetches only missing or damaged entries and refuses unapproved responses | red |
| prepared-map-packs / Reproducibility check | Committed evidence was edited | `test/maps/downloaded_pack_test.dart` | rejects edited evidence before artwork acquisition | red |
| prepared-map-packs / Reproducibility check | Committed output was edited | `test/maps/downloaded_pack_test.dart` | rejects extraneous files and a missing or unbound pin table | red |
| prepared-map-packs / Reproducibility check | Manifest no longer matches its generation id | `test/maps/downloaded_pack_test.dart` | refuses an active pointer that no longer binds the manifest | red |
| prepared-map-packs / Rebuild and promote | Only provenance changes | `test/maps/downloaded_pack_test.dart` | promotes only controls without changing artwork pins | red |
| prepared-map-packs / Rebuild and promote | Manifest values change without a file change | `test/maps/map_change_report_test.dart` | reports changed map manifest values without output changes | green |
| prepared-map-packs / Rebuild and promote | Artwork bytes change | `test/maps/downloaded_pack_test.dart` | reports and records a deterministic changed vector on rebuild | red |
| prepared-map-packs / Rebuild and promote | Validation fails | `test/maps/downloaded_pack_test.dart` | invalid rebuild retains ignored scratch and leaves assets alone | red |
| prepared-map-packs / Rebuild and promote | Asset declaration markers missing | `test/maps/downloaded_pack_test.dart` | rejects bad asset markers and interrupted promotion before fetching | red |
| prepared-map-packs / Rebuild and promote | Interrupted earlier promotion | `test/maps/downloaded_pack_test.dart` | rejects bad asset markers and interrupted promotion before fetching | red |
| prepared-map-packs / Metadata-only preservation | Metadata changes without artwork changes | `test/maps/downloaded_pack_test.dart` | changes six marker inputs without changing artwork pins | red |
| prepared-map-packs / Metadata-only preservation | Artwork or calibration drifts | `test/maps/map_generation_inputs_test.dart`, `test/maps/downloaded_pack_test.dart` | metadata preservation rejects forbidden artifact differences; metadata-only promotion refuses changed canonical pins | red |
| prepared-map-packs / Metadata-only preservation | Reviewed floor ownership no longer matches | `test/maps/map_generation_inputs_test.dart` | metadata renewal omits stale floor ownership | green |
| prepared-map-packs / Staged artwork refresh | Changed artwork stages without publication | `test/maps/artwork_refresh_test.dart` | stages independently reviewed artwork without active writes | red |
| prepared-map-packs / Staged artwork refresh | No artwork change or evidence-only change | `test/maps/artwork_refresh_test.dart` | evidence-only staging does not claim a visual change | red |
| prepared-map-packs / Staged artwork refresh | Baseline inputs and reviewed calibration | `test/maps/artwork_refresh_test.dart` | stages independently reviewed artwork without active writes | red |
| prepared-map-packs / Staged artwork refresh | Fetch or candidate failure | `test/maps/artwork_refresh_test.dart` | refuses unreviewed delivery without producing a validated stage | red |
| prepared-map-packs / Reviewed source admission | Changed locked source | `test/maps/artwork_refresh_test.dart` | refuses unreviewed delivery without producing a validated stage | red |
| prepared-map-packs / Reviewed source admission | Reviewed source matches | `test/maps/artwork_refresh_test.dart` | stages independently reviewed artwork without active writes | red |
| prepared-map-packs / Reviewed source admission | Supported identity is invalid or a new unsupported identity appears | `test/maps/artwork_refresh_test.dart` | diagnoses unsupported identities and refuses ambiguous supported identities | red |
| prepared-map-packs / Reviewed source admission | Metadata changes do not block artwork staging | `test/maps/artwork_refresh_test.dart` | staged artwork does not require marker identities to match historical maps | red |
| prepared-map-packs / Frozen evidence and calibration | Reproduction from frozen candidate | `test/maps/artwork_refresh_test.dart` | an art-free staged candidate reproduces with only the pinned cache and its controls | red |
| prepared-map-packs / Frozen evidence and calibration | Evidence is missing or corrupted | `test/maps/artwork_publication_test.dart` | invalidCandidateOrBaselineDoesNotWrite | red |
| prepared-map-packs / Frozen evidence and calibration | Calibration or reviewed ownership no longer matches | `test/maps/artwork_refresh_test.dart` | rejects a staged source that conflicts with reviewed calibration | red |
| prepared-map-packs / Frozen evidence and calibration | Marker ownership no longer matches | `test/maps/artwork_refresh_test.dart` | staged artwork preserves conditional marker overrides | red |
| prepared-map-packs / Explicit publication | Candidate is explicitly published | `test/maps/artwork_publication_test.dart` | publishesStagedCandidate | red |
| prepared-map-packs / Explicit publication | Corrupt candidate or invalid baseline | `test/maps/artwork_publication_test.dart` | rejects self-consistent changes to stage controls before writing | red |
| prepared-map-packs / Explicit publication | Publication is interrupted | `test/maps/artwork_publication_test.dart` | reportsPublicationRecoveryPhases | green |
| prepared-map-packs / Independent workflows | Pending source and calibration changes | `test/maps/downloaded_pack_test.dart` | check and rebuild ignore pending replacement sources | red |
| prepared-map-packs / Independent workflows | Metadata-only preservation fails | `test/maps/downloaded_pack_test.dart` | metadata-only promotion refuses changed canonical pins | red |
| prepared-map-packs / Reviewed floor order | A reviewed floor permutation is promoted | `test/maps/downloaded_pack_test.dart` | promotes only a reviewed floor permutation without changing pins | red |
| prepared-map-packs / Reviewed floor order | The reviewed order is not a permutation | `test/maps/map_generation_inputs_test.dart` | reviewed order rejects a non-permutation | green |
| prepared-map-packs / Reviewed floor order | The permutation would change raster stacking | `test/maps/map_generation_inputs_test.dart` | order-only rebuild rejects reversed overlapping raster overlays | green |
| prepared-map-packs / Reviewed floor order | The candidate drifts beyond the reorder | `test/maps/map_generation_inputs_test.dart` | order-only admission rejects source-index and candidate drift | green |
| prepared-map-packs / Request identifies Targrid | An offline map preparation fetch identifies Targrid | `test/maps/downloaded_pack_test.dart` | refetches only missing or damaged entries and refuses unapproved responses | red |
| prepared-map-packs / Request identifies Targrid | Secondary source identifies Targrid | `test/maps/artwork_refresh_test.dart` | non-art requests use the preparation agent and exact source locks | red |
| runtime-map-artwork / Release-mode reproduction | Release-mode reproduction | `test/maps/runtime_artwork_aot_test.dart` | release install reproduces cache-selected hashes for all thirteen maps | red |
| runtime-map-artwork / Release-mode reproduction | Release-mode reproduction from re-encoded PNGs | `test/maps/runtime_artwork_aot_test.dart` | independently re-encoded drawn and transparent fixtures reproduce canonical hashes | red |
| runtime-map-artwork / Release-mode reproduction | Hosted qualification cache is missing or damaged | `test/maps/runtime_artwork_aot_test.dart` | qualification refuses a missing or damaged cache without HTTP | red |
| runtime-map-artwork / Release-mode reproduction | Preparation is incomplete or differs | `test/maps/runtime_artwork_prepare_test.dart` | refuses incomplete or corrupted output and a mismatched scene or codec | green |
| runtime-map-artwork / Honest no-art availability | Clean profile before download | `test/ui/runtime_artwork_settings_test.dart` | clean profile offers download without a bundled asset read | red |
| runtime-map-artwork / Honest no-art availability | Saved artwork is being verified | `test/ui/runtime_artwork_settings_test.dart` | pending local verification does not look like a load failure | red |
| runtime-map-artwork / Honest no-art availability | Missing map fails to install | `test/ui/runtime_artwork_settings_test.dart` | a failed map stays unavailable and links to a retry in Maps | red |
| runtime-map-data / Last-good and fallback | Old cache and failure | `test/application/live_map_data_controller_test.dart` | a failed refresh keeps the cache and reports the failure | green |
| runtime-map-data / Last-good and fallback | Cache unavailable | `test/application/live_map_data_controller_test.dart` | file-backed artwork without a mode cache keeps the labelled bundled marker fallback | green |
| runtime-map-data / Last-good and fallback | Artwork unavailable | `test/ui/runtime_artwork_settings_test.dart` | a failed map stays unavailable with cached markers | red |
| runtime-map-data / Last-good and fallback | Broken bundle | `test/application/live_map_data_controller_test.dart` | a broken pack reports the map unavailable and does no work | green |
| runtime-map-data / Last-good and fallback | Map artwork is installed without a marker refresh | `test/application/live_map_data_controller_test.dart` | an artwork-only replacement neither resets marker state nor starts a GET | green |
| release-bundle-integrity / Download plan only | Art-free release bundle | `test/tool/vision/check_bundle_test.dart`, hosted `build:release` | accepts exact art-free controls alongside the project icons | red |
| release-bundle-integrity / Download plan only | Map artwork is packaged | `test/tool/vision/check_bundle_test.dart` | rejects map art in active, stale, and misplaced bundle paths | red |
| release-bundle-integrity / Download plan only | Required download data is absent or mismatched | `test/tool/vision/check_bundle_test.dart` | rejects missing, stale or edited release controls | red |
| settings-page / Artwork progress | Installation in progress | `test/ui/runtime_artwork_settings_test.dart` | first-run consent names the hosts, opens Maps, and shows ordered per-map progress | green |
| settings-page / Artwork progress | Installation fails with a usable map | `test/ui/runtime_artwork_settings_test.dart` | refused replacement keeps an earlier verified map available | red |
| settings-page / Artwork progress | Installation fails without a usable map | `test/ui/runtime_artwork_settings_test.dart` | a failed map stays unavailable and links to a retry in Maps | red |

## 1. Architecture and proof inputs

- [x] 1.1 Record ADR-0063 and update the architecture index, affected CI/pack contracts, ownership and failure states. Carry C2, C3, C6, C9 and C10. Run strict OpenSpec validation and check the new architecture links and ADR precedence.
- [x] 1.2 Verify A1 and A2 before depending on live sources or the bundle inventory: retain change 2's production and all-original evidence, record the cold-cache and actual bundle commands and compare their results in integration. Do not fetch or build locally without the gaming check. If cold admission changes, fail closed and apply design-drift rules rather than re-pin. Verify the source and retained image inventories against the approved design.

## 2. Shared source cache and downloaded pack

- [x] 2.1 Write failing synthetic tests for art-free control closure, bound PNG pins, compiler mismatch, exact/mixed reproduction, cache damage, equivalent and changed pixels, redirect, refusal before transport, literal representation on output and warm encoder drift. Keep fast fixtures independent of committed art and local production caches.
- [x] 2.2 Share the profile-independent bounded file and representation checks, atomic writes and cache admission with the Dart tools. Verify fixed headers, no redirects, limits, original hashes, canonical substitutions, rehash and retention of active sources when staging replacements (C1). Rerun app cache, downloader and prepare callers.
- [x] 2.3 Implement downloaded control format and shared allowlist, pin-table binding, toolchain provenance and cold/warm `maps:check` and rebuild. Keep output oracles distinct from actual source representations; add source-pin diagnostics and route encoder drift to migration, never rebuild (C8). Rework budget checks from verified cache and historical originals and retain vector-format, floor order and six-source metadata-only preservation tests (C4). Verify scoped map preparation tests and changes to `mise.toml` and `AGENTS.md`.
- [x] 2.4 Migrate the active pack from the exact checked baseline. Preserve source, map record and output pins; drop tracked art and all Flutter art declarations. Verify the changed pack's exact non-art closure, no rejected asset path in the generated block, the runtime load and source-plan tests, and source provenance. Carry C1–C4.

## 3. Stage and publish reviewed artwork

- [ ] 3.1 Write failing replacement-stage and publication scenarios, including edited, self-consistent stage controls, unapproved pixels, paused publication, missing metadata and active-source survival when a replacement fails.
- [ ] 3.2 Drive `maps:artwork:refresh` from the active plan and any independently reviewed replacement records. Require `maps:artwork:publish` to re-derive and compare before changing anything, then publish the exact verified staged copy (C7). Update the pin-derivation tool for reviewed originals and the explicit encoder-only workflow. Verify the new tests, existing independent metadata/calibration and publication recovery tests, and README maintenance commands.

## 4. Remove runtime artwork fallback

- [x] 4.1 Add failing tests for no scene demand on metadata-only startup, saved-map verification pending, partial installs, unavailable retry and failed or corrupted local art. Record actual artwork reads/requests, not controller wiring; use explicit event gates. Update tests that assumed bundled fallback and keep test-only scene fixtures art-free or independently synthetic.
- [x] 4.2 Remove the runtime bundle branch and connect Map/Settings to local-only availability while preserving per-map verification, consent, earlier compatible generation, last-good scene and separate marker refresh (C5). Rerun the widget and service suites in the test map; capture the clean-profile and unavailable states in an offline widget test, not against the owner's profile.

## 5. Bundle, CI and documentation

- [ ] 5.1 Add failing offline bundle cases for each drawing format, stale/misplaced files and missing or changed controls. Prove an art-free synthetic release passes with the existing marker icons and logo. Add qualification cases for a missing/damaged cache, approved original-or-canonical output hashes across all 13 maps, and independent drawn and witness re-encodings (C8, C10).
- [ ] 5.2 Wire the art-free bundle step into `bundle:check` and the validated source cache and qualification into reusable hosted CI. Verify named failure paths, complete bundle pass, workflow tests, cache restore key and default-branch-only save. Ensure no checked-in or bundled artwork fixture is an input to fast tests or qualification after the cutover.
- [ ] 5.3 [evidence] Update README's Map overview, build/maintenance commands and licence section, and THIRD_PARTY_NOTICES's Map attribution section. Verify both name player download, tarkov.dev and GitHub, and art-free releases. Remove all reviewed map-art screenshots named in the design, update README, `PRODUCT.md`, `.impeccable` provenance and the source evidence history in `docs/qualification/m0/provenance.json`; retain historical `docs/plans/2026-10-06-0242-feat-m1-manual-item-decisions-plan.md` text. Audit remaining tracked images and record the disposition and exact removed paths for the owner's separate purge plan → evidence/art-inventory.md

## 6. Integration and build evidence

- [ ] 6.1 [evidence] Record actual cold/warm map-tool reproduction and cache AOT results, exact and canonical pin counts, bundle negative cases and real Release bundle pass, scope of analysis and fast tests, and any unverified user criteria. Run one heavy local job at a time after the gaming check; use hosted CI when blocked. Run the release-notes check and strict OpenSpec validation. Keep main CI verification pending until merge → evidence/verification.md

## Workflow follow-up

- Obtain owner build OK before shipping, then run Claude pre-ship review. Ship and watch the PR until code CI is green and Codex and KintsugiReview are answered with no unresolved threads.
- Archive and sync on the PR branch, validate the archive, and stop for the owner to merge. The owner's clean-profile first run and post-merge purge remain M12 exit criteria. No release or history rewrite in this PR.
