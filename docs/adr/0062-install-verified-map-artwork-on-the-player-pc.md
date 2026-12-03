# 0062 - Install verified map artwork on the player's PC

- Status: accepted
- Date: 2026-12-03
- Change: `add-runtime-map-art` (M12)
- Partly supersedes: [ADR-0005](0005-native-map-prepared-packs.md), offline-only artwork preparation and bundled-only runtime trust; [ADR-0033](0033-map-packs-proven-by-reproduction.md), active-bundle-only runtime selection; [ADR-0035](0035-live-map-data.md), prohibition on runtime artwork acquisition and exclusive bundled artwork source; [ADR-0036](0036-place-labels-are-pack-owned.md), bundled-only loader assumption; [ADR-0050](0050-floor-extents-are-pack-owned.md), active-only loading and no fallback reader. The existing format, floor, label and marker authorities are unchanged.

## Context

Targrid currently ships the reviewed map artwork. M12 moves artwork acquisition and preparation to the player's PC. The app must use artwork matching its release's reviewed inputs and keep usable maps when installation stops or fails.

## Decision

- The app release owns each map's SHA-256 source pins, expected map record and prepared output inventory. Only an explicit player action downloads SVG or PNG inputs from the two named HTTPS hosts, with fixed format and encoding headers. Byte matches keep the original file. A re-encoded PNG may be admitted only when the exact SHA-256 of its reviewed 256×256 RGBA8 pixels matches after zeroing RGB at alpha zero. Cache a fresh canonical PNG only if it matches its release-pinned file hash. Derive those two additional pins from the unchanged committed originals, including transparent witnesses. Live marker refresh remains independent.
- The app and offline tools share one artwork preparer. An isolate runs the app's preparation. The app checks scene, exact output paths and hashes before publication, using the canonical hashes only for tiles or witnesses derived from admitted canonical PNGs. A Dart AOT qualification prepares all 13 maps from original pinned fixtures without HTTP and proves canonical outputs with offline re-encoded fixtures.
- Publish each complete map as an immutable local generation. A local map counts as current only when its verified output inventory and map record match the release, including authorized PNG representations. Prefer a current local map, the current bundle, then a verified and labelled older compatible local map. If content has changed and no approved source is usable, the map is unavailable. An explicit install still attempts any non-current map. The scene and its byte source share an immutable identity; bundled and local asset paths do not alias in the native cache.
- One profile writer installs or prunes at a time. Readers lease generations for all file reads and pending scene work. Cleanup cannot delete a generation leased by another window. If pruning is blocked, an older usable map is kept. Another window can pick up new commits through its next install action or restart without downloading those sources again.

## Rejected alternatives

- A complete repository rebuild on the player's PC needs snapshots and terms that are not artwork. Copying prepared bytes or using a second normalizer would not prove the app reproduces the reviewed result.
- Replacing files in the active directory can expose partial artwork. Publishing only after the whole pack builds prevents players from using finished maps.

## Consequences

- This app-side change retains the existing bundled art, committed pack format, offline tooling contracts and repository promotion rules. It does not release separately from `unbundle-map-art`.
- When the next change removes bundled art, it must retain the trusted plan inputs in the bundle: the active manifest with tile paths and hashes, frozen source index, canonical PNG pin table, calibration and interactive metadata. The art-free bundle check must admit those files. The release-mode and byte-budget checks must use the hash-checked source cache instead of committed artwork fixtures. Pending verification and uninstalled artwork must link players to Maps in Settings rather than showing a load error.
- Some original PNG bytes cannot be downloaded again. Before removing the originals, the next change must preserve a private hash-checked copy for original proof and tooling, or adopt the canonical hashes for those tooling proofs while preserving a source for future pin-table derivation.
- A future unsupported preparation or codec version cannot use local installations in that format. Once artwork is no longer bundled, such a change needs a plan for offline players who cannot reinstall immediately.
- Reversal cost is high. The release source and output contracts, local store and renderer handoff must align.
