# Verification

The active downloaded-art generation is `6023bcbc2752bbe6581df7f37ef7602eb555bda29373c7ce138dd08be332c7f5`. Its 13 map records and all 1,321 original output rows retain the reviewed baseline identities. The generation adds the canonical PNG table as a hashed control. The original source index did not change.

## Map preparation and installation

- `mise run maps:check` on an empty source cache, then `mise run maps:check -- --cache-only`: both reproduced the reviewed manifest and output inventory. The cache held 1,068 exact sources, including all ten SVGs, and 118 verified canonical PNGs. Both checks re-encoded all 1,176 distinct PNGs to prove their canonical file pins.
- `test/maps/downloaded_artwork_publication_test.dart`: the publisher rejected self-consistent changes to the staged notice and its manifest hash. With publication paused before the pointer switch, the existing controls remained active. After resuming, publication used the exact verified copy, not the staged file changed during the pause.
- `test/maps/runtime_artwork_aot_test.dart`: a compiled release-mode executable installed all 13 maps and verified all 1,296 installed artwork output paths. The verified-cache pass made no HTTP requests and installed 72,540,663 bytes. A second pass supplied independent re-encodings of one drawn tile and one transparent witness through two fake HTTP responses; all paths and permitted hashes still matched (72,545,236 bytes).
- The cache tests refused missing or damaged entries in cache-only mode, rejected changed visible pixels and named the pin when a warm canonical entry failed to reproduce. The archived change 2 evidence also covers the all-original AOT run and the original/canonical mixed source-size bound.
- `test/application/runtime_map_artwork_controller_test.dart` and `test/ui/runtime_artwork_settings_test.dart`: offline coverage of first-run consent, no bundled-art reads, saved-map verification pending, partial installs, unavailable maps, and retry. No app or game was launched for these tests.

## Static and fast checks

- `mise run analyze`: no issues.
- `mise run test`: 3,985 fast Flutter tests and 165 progress package tests passed.
- The focused suite ran 218 tests, including the resized Map unavailable view, replacement of a ready local scene, workflow cache rules, and bundle rejection for original SVG, compiler SVG, vectors, PNGs, witnesses, misplaced or stale art, missing controls and changed controls. The art-free synthetic release passed with its verified marker icons and logo.
- `mise run release-notes -- --check openspec/changes/unbundle-map-art/proposal.md` and `openspec validate unbundle-map-art --strict` passed.
- `mise run build:release` built `0.11.0+574` and `bundle:check` passed all nine steps, including `downloaded-map-artwork`, `map-marker-icons`, and `app-icon`. The first run timed out at the NuGet v2 package endpoint. The package from NuGet's v3 flat container matched the existing lock's size and SHA-256; the build re-verified it in the cache. Neither the lock nor any map pin changed.

## Remaining owner checks

The owner's first launch with a clean profile, CI on `main` after merge, and the separately planned history purge are unverified here. This change did not tag or publish a release or rewrite history.
