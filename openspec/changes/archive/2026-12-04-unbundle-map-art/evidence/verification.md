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

## Pre-ship review input

Pre-ship review input scoped by owner decision (item 294): binary image deletions and the generated pin file listed by name; full diff overflowed Claude's context window.

The 1,232 removed binaries are 1,192 PNGs and 40 compiled vectors. All remaining text, including the 90 removed SVGs, is in the review input. The active generation's `runtime-png-pins.json` is a generated schema-version-1 table with 1,176 rows: original byte SHA-256, canonical RGBA pixel SHA-256, canonical PNG byte SHA-256, and canonical byte length.

The `runtime_png_pins.dart originals` smoke test used a hash-verified Customs tile, reproduced its committed pin row exactly, and passed the independent Pillow pixel comparison. The warm map check and release AOT test regenerate every canonical PNG and verify its pinned byte hash.

The first Claude pass found missing downloaded-workflow tests and inaccurate test names in the task map. The follow-up added eight synthetic scenarios for the downloaded check, rebuild, metadata renewal, floor order, stage and encoder migration. The tests caught a failed rebuild deleting the candidate instead of preserving it. The failure now leaves its named scratch for diagnosis without changing the active pack or Flutter asset declarations. The follow-up run passed all 35 downloaded-workflow, cache, and frozen-input tests.

## Remaining owner checks

The owner's first launch with a clean profile, CI on `main` after merge, and the separately planned history purge are unverified here. This change did not tag or publish a release or rewrite history.
