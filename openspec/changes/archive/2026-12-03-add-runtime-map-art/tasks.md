# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| runtime-map-artwork / Artwork requests stay within the release allowlist | An allowed source is requested | `test/maps/runtime_artwork_download_test.dart` | requests the pinned carrier with fixed headers and no credentials | green |
| runtime-map-artwork / Artwork requests stay within the release allowlist | A vector has served and repository URLs | `test/maps/runtime_artwork_plan_test.dart` | uses the pinned GitHub revision including for Interchange | green |
| runtime-map-artwork / Artwork requests stay within the release allowlist | Unapproved request target | `test/maps/runtime_artwork_download_test.dart` | refuses disallowed targets before making requests | green |
| runtime-map-artwork / Artwork requests stay within the release allowlist | A pinned URL redirects | `test/maps/runtime_artwork_download_test.dart` | refuses a redirect even to another approved carrier | green |
| runtime-map-artwork / Artwork downloads are bounded | Shared sources stay within the limits | `test/maps/runtime_artwork_download_test.dart` | deduplicates and never has more than four requests active | green |
| runtime-map-artwork / Artwork downloads are bounded | A body or the total exceeds its limit | `test/maps/runtime_artwork_download_test.dart` | rejects a streamed body or aggregate overflow without admitting it | green |
| runtime-map-artwork / Only pinned artwork enters the cache | Resume with verified cached artwork | `test/maps/runtime_artwork_install_test.dart` | an interrupted map resumes from the verified source cache | green |
| runtime-map-artwork / Only pinned artwork enters the cache | An equivalent PNG is re-encoded | `test/maps/runtime_artwork_png_test.dart` | admits a distinct encoding only when canonical pixels match; admits a packed indexed PNG with transparency; admits a grayscale PNG with a transparent sample; admits an Adam7 PNG matching the reviewed pixels | green |
| runtime-map-artwork / Only pinned artwork enters the cache | A source does not match an authorized representation | `test/maps/runtime_artwork_install_test.dart`, `test/maps/runtime_artwork_png_test.dart` | rejects a wrong SVG hash, keeps its old map and installs independent Customs; refuses different RGB at nonzero alpha | green |
| runtime-map-artwork / Only pinned artwork enters the cache | A cached file is damaged | `test/maps/runtime_artwork_install_test.dart` | uses only canonical bytes on disk and downloads again when that cache file is damaged | green |
| runtime-map-artwork / Local artwork preparation reproduces the reviewed pack | Release-mode reproduction | `test/maps/runtime_artwork_aot_test.dart` | release install reproduces the original pack and pinned canonical alternatives | green |
| runtime-map-artwork / Local artwork preparation reproduces the reviewed pack | Release-mode reproduction from re-encoded PNGs | `test/maps/runtime_artwork_aot_test.dart` | release install reproduces the original pack and pinned canonical alternatives | green |
| runtime-map-artwork / Local artwork preparation reproduces the reviewed pack | Preparation is incomplete or differs | `test/maps/runtime_artwork_prepare_test.dart` | refuses incomplete or corrupted output and a mismatched scene or codec | green |
| runtime-map-artwork / A map is available as soon as its generation commits | A map becomes ready while more are queued | `test/maps/runtime_artwork_install_test.dart` | publishes Factory before Customs finishes and preserves an interrupted earlier Customs on restart | green |
| runtime-map-artwork / A map is available as soon as its generation commits | A replacement download is interrupted | `test/maps/runtime_artwork_install_test.dart` | publishes Factory before Customs finishes and preserves an interrupted earlier Customs on restart | green |
| runtime-map-artwork / A map is available as soon as its generation commits | Currently displayed artwork is replaced | `test/maps/map_controller_test.dart`, `test/application/runtime_map_artwork_controller_test.dart` | selected replacement keeps its old map and scene until the winning file demand is ready; a late artwork handoff cannot restore a previous selection; reports a refused scene and keeps the previous map until retry succeeds | green |
| runtime-map-artwork / A map is available as soon as its generation commits | An independent map follows a failed map | `test/maps/runtime_artwork_install_test.dart`, `test/maps/runtime_artwork_store_test.dart` | rejects a wrong SVG hash, keeps its old map and installs independent Customs; a leased leftover generation does not block independent maps | green |
| runtime-map-artwork / A map is available as soon as its generation commits | Another window is installing | `test/maps/runtime_artwork_install_test.dart` | a second writer does not request anything and later uses published maps | green |
| runtime-map-artwork / A map is available as soon as its generation commits | Another window finished installing | `test/maps/runtime_artwork_install_test.dart` | a second writer does not request anything and later uses published maps | green |
| runtime-map-artwork / Artwork download starts only with consent | Player accepts first-run download | `test/ui/runtime_artwork_settings_test.dart` | first-run consent names the hosts, opens Maps, and shows ordered per-map progress | green |
| runtime-map-artwork / Artwork download starts only with consent | Player postpones download | `test/ui/runtime_artwork_settings_test.dart` | Not now survives reopening and Settings offers an explicit retry after a refused Labyrinth map | green |
| runtime-map-artwork / Artwork download starts only with consent | The app cannot remember postponement | `test/ui/runtime_artwork_settings_test.dart` | a failed Not now save reports the failure and admits no requests | green |
| runtime-map-artwork / Artwork download starts only with consent | Repeated action during installation | `test/maps/runtime_artwork_install_test.dart` | publishes Factory before Customs finishes and preserves an interrupted earlier Customs on restart | green |
| prepared-map-packs / Only the active generation is ever used | Active generation loads | `test/maps/runtime_artwork_store_test.dart` | ignores staging and prefers current local, then current bundle, then earlier local | green |
| prepared-map-packs / Only the active generation is ever used | Local artwork is installed for some maps | `test/maps/runtime_artwork_store_test.dart` | ignores staging and prefers current local, then current bundle, then earlier local | green |
| prepared-map-packs / Only the active generation is ever used | A local map installed from canonical PNGs is current | `test/maps/runtime_artwork_store_test.dart` | a canonical receipt is current only when its files use the stated representation | green |
| prepared-map-packs / Only the active generation is ever used | The newest local artwork is unusable | `test/maps/runtime_artwork_store_test.dart` | ignores staging and prefers current local, then current bundle, then earlier local | green |
| prepared-map-packs / Only the active generation is ever used | An older installed map does not replace newer bundled artwork | `test/maps/runtime_artwork_store_test.dart` | ignores staging and prefers current local, then current bundle, then earlier local | green |
| prepared-map-packs / Only the active generation is ever used | An older installed map remains available without bundled artwork | `test/maps/runtime_artwork_install_test.dart` | publishes Factory before Customs finishes and preserves an interrupted earlier Customs on restart | green |
| prepared-map-packs / Only the active generation is ever used | Active generation is broken | `test/maps/map_controller_test.dart`, `test/maps/runtime_artwork_store_test.dart` | broken active pack surfaces as the map load error; ignores staging and prefers current local, then current bundle, then earlier local | green |
| prepared-map-packs / Only the active generation is ever used | Older preparation version | `test/maps/runtime_artwork_store_test.dart` | a validly sealed receipt cannot opt into an unsupported preparation format | green |
| runtime-map-data / Last-good data and honest fallback | Old cache and failure | `test/application/live_map_data_controller_test.dart` | a failed refresh keeps the cache and reports the failure | green |
| runtime-map-data / Last-good data and honest fallback | Cache unavailable | `test/application/live_map_data_controller_test.dart` | file-backed artwork without a mode cache keeps the labelled bundled marker fallback | green |
| runtime-map-data / Last-good data and honest fallback | Broken bundle | `test/application/live_map_data_controller_test.dart` | a broken pack reports the map unavailable and does no work | green |
| runtime-map-data / Last-good data and honest fallback | Map artwork is installed without a marker refresh | `test/application/live_map_data_controller_test.dart` | an artwork-only replacement neither resets marker state nor starts a GET; a changed artwork binding re-derives cached and in-flight markers without a second GET | green |
| settings-page / Settings sections and their order | Sidebar order | `test/ui/settings_page_test.dart` | sidebar lists the sections in order | green |
| settings-page / Settings sections and their order | Jump to a section | `test/ui/settings_page_test.dart` | settings-page: Jump to a section | green |
| settings-page / Settings sections and their order | Jump to Alerts | `test/ui/settings_page_test.dart` | settings-page: Jump to Alerts | green |
| settings-page / Settings sections and their order | Jump to Diagnostics | `test/ui/settings_page_test.dart` | settings-page: Jump to Diagnostics | green |
| settings-page / General, Live scan and Map sections | Game mode | `test/ui/settings_page_test.dart` | settings-page: Game mode | green |
| settings-page / General, Live scan and Map sections | Scan key refused | `test/ui/settings_page_test.dart` | settings-page: Scan key refused | green |
| settings-page / General, Live scan and Map sections | Live scan unavailable | `test/ui/settings_page_test.dart` | settings-page: Live scan unavailable | green |
| settings-page / Maps shows artwork installation progress | Installation in progress | `test/ui/runtime_artwork_settings_test.dart` | first-run consent names the hosts, opens Maps, and shows ordered per-map progress | green |
| settings-page / Maps shows artwork installation progress | Installation fails with a usable map | `test/ui/runtime_artwork_settings_test.dart` | Not now survives reopening and Settings offers an explicit retry after a refused Labyrinth map | green |

## 1. Decisions and input evidence

- [x] 1.1 Record ADR-0062 and update the component, ownership, runtime contract and resource sections and index in `openspec/architecture.md`. Carry C1, C4, C8 and C10–C14; check links and run `openspec validate add-runtime-map-art --strict`. Record the effect of a future unsupported codec or preparation version on offline maps.
- [x] 1.2 Record the completed byte and pixel audit and the owner's decision to keep the baseline. The production-header and admission recheck for A1 is a pre-ship gate in task 6.1.
- [x] 1.3 Add and run failing plan tests for exact production input closure, exact revision URL selection, complete canonical PNG pins (including transparent witnesses) and A2 size headroom. Cover all-original, all-canonical and worst mixed representations for maximum input body, distinct-source sum, per-map and total outputs, receipts, witnesses and control documents.
- [x] 1.4 Implement the release plan and confirm the plan tests pass. Bind all 13 manifests to their exact planned source paths, scene fields and output inventory. Derive and verify the versioned PNG pin table and canonical file lengths from committed originals without changing the existing pack. An independent decoder must compare canonical RGBA8 from every original and its fresh canonical file, and the originals must not carry color-management metadata that changes the scene. Carry C2 and C9.

## 2. Verified preparation and downloads

- [x] 2.1 Add and run failing output and fake HTTP tests for corrupt/missing outputs, malformed targets, redirects, fixed request headers, request concurrency, cancellation, and per-body and aggregate byte caps. For PNG admission, accept different RGB at alpha zero, refuse alpha 0→1 with unchanged RGB, and refuse changed RGB at nonzero alpha. Also refuse malformed, animated and wrong-size PNGs, lossy 16-bit→8-bit conversion and IDAT streams that exceed the raster's exact scanline length; the last case may not grow the raster buffer.
- [x] 2.2 Move the shared per-map artwork operation to the app library and call it from the offline tools. Run the same importable preparation path in a disposable isolate; compare scene and output identity before passing work to publication. Run focused fixture tests for both callers and the repository's existing `maps:check` when the gaming gate permits it. Keep the tool's command behavior, flags and format. Carry C4 in the ADR and the shared code contract.
- [x] 2.3 Reuse the shared bounded HTTP body reader for the artwork downloader. Verify the fake HTTP tests and the existing catalog download tests; flip the download rows green. Keep the local hash cache separate from network validators.

## 3. File-backed generations and install lifecycle

- [x] 3.1 Add and run failing temporary-profile tests for cache rehash/retry, interrupted download and restart, partial completion, later independent maps, retention, disk corruption, profile-writer contention, another window's published data, and stale/local/bundled source precedence. Use a second process for actual file lease behavior and explicit signals for interruption.
- [x] 3.2 Add and run the failing AOT qualification before implementing the install lifecycle. It builds the production plan, seeds only its pinned source hashes, refuses all HTTP, runs the production install and compares complete regenerated output inventories against independent committed hashes for all 13 maps. A second offline pass supplies equivalent tiles and transparent witnesses made with an independent PNG encoder through fake HTTP and checks their canonical outputs and unchanged remaining inventory. Keep temp output isolated and report wall times without a timing assertion.
- [x] 3.3 Implement the cache, staged per-map commit, immutable file reader, safe pruning and app-independent install lifecycle. Verify all storage and install scenarios, including cancellation/failed rename without losing a usable map, and flip the rows green. Carry C3, C5, C8, C9 and C12.
- [x] 3.4 Run the completed AOT qualification and record its actual result. Check that the existing qualification command discovers it without a CI or `maps:*` tooling change. Flip the release-mode rows green only when all 13 maps reproduce the originals and the re-encoded fixtures reproduce canonical outputs.

## 4. Map handoff and marker independence

- [x] 4.1 Add and run failing tests for in-view publication, source-specific cache identities, stale scene work, retention of durable pin coordinates and marker refresh independence across unchanged and changed bindings.
- [x] 4.2 Wire `AppServices`, the map controller and the scene loader to per-map availability. Keep old selected-map metadata and scene until the winning replacement is ready; reuse mode markers or rederive from stored data without a GET. Verify map-controller and live-map data consumer tests and flip their rows green. Carry C5, C6 and C8.

## 5. Settings and first run

- [x] 5.1 Add and run failing widget tests for host-naming first-run consent, remembered dismissal, failed preference write, per-map progress and failure/retry. Update the existing sidebar-order assertion to Maps.
- [x] 5.2 Add the Maps section and first-run dialog with existing Ember controls and document the section in X12. Leave the marker-data refresh action independent and Save marker filters reachable. Rerun the affected widget tests, including the unchanged Settings map rows, and flip the UI rows green. Verify the actual surface only with an offline test setup after confirming the game is closed; the owner's clean-profile download stays at milestone close.

## 6. Integration evidence

- [x] 6.1 [evidence] Verify A1 with the production request headers and admission rules, with the gaming gate clear. Use one approved carrier per required pin, no additional hosts, pin edits, or player profile. Stop on a true mismatch and use the design-drift rule. Record the original and canonical AOT output hash parity, fake HTTP and interruption results, and scoped checks run, including skipped local verification and the source availability check without marking the owner's check as passed → evidence/verification.md
- [x] 6.2 Check the pinned Flutter analyzer and the project's fast offline suite, or use the same CI gates if the gaming check prohibits heavy local work. Run `mise run release-notes -- --check openspec/changes/add-runtime-map-art/proposal.md` and `openspec validate add-runtime-map-art --strict` before handoff.

## Workflow follow-up

- Run Claude pre-ship review. Ship and watch the PR until code CI is green and all Codex and KintsugiReview threads are answered and resolved.
- Archive and sync the change on the PR branch, validate the archive, and stop for the owner to merge. Do not start a release.
