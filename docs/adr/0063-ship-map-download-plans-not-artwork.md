# 0063 - Ship map download plans, not artwork

- Status: accepted
- Date: 2026-12-03
- Change: `unbundle-map-art` (M12)
- Amends: [ADR-0024](0024-hosted-ci-runs-every-offline-gate.md) (map input cache and qualification), [ADR-0025](0025-release-packaging.md) (release contents), [ADR-0033](0033-map-packs-proven-by-reproduction.md) (source and file closure), [ADR-0034](0034-metadata-refresh-preserves-prepared-artwork.md) (preservation), and [ADR-0062](0062-install-verified-map-artwork-on-the-player-pc.md) (artwork selection, PNG pin storage, future derivation and qualification).

## Context

The installer can prepare every map on a player's PC. The repository and Windows releases no longer need to carry the map artwork or source copies. A live CDN can return a re-encoded PNG instead of the original bytes, so an exact-byte-only tooling gate would not work for every reviewed tile.

## Decision

- Keep an immutable metadata generation. Explicitly mark its artwork as downloaded. Bind the source index, original artwork output hashes and the PNG pin table to its manifest. Only the exact pack control files enter the repository and Flutter bundle. Release and packaging checks compare the bundled controls with the verified checkout and refuse map art. Existing project icons and OCR assets keep their own checks.
- Share one bounded, allowlisted artwork downloader and source-cache admission with the app. Keep an exact original when its file hash matches. Otherwise admit only a static 256×256 PNG whose exact row-major RGBA8 pixel hash matches after zeroing RGB at alpha zero, and store only its pinned canonical PNG. SVGs and compiled vectors remain exact-byte. CI rehashes cached inputs; the Actions key speeds up downloads but authorizes nothing. The cache and private preparation directories are not release assets.
- Prove each prepared scene and output against its pinned representation. `maps:check` and release-mode qualification regenerate canonical bytes even from an already-canonical cache file. They record encoder dependencies and the Dart SDK as provenance. A cold `maps:check` fetches missing pins; release-mode qualification consumes a verified cache without requests and fails, not skips, when it is missing or damaged.
- Default rebuild and metadata-only renewal use active approved pins. Metadata-only renewal keeps both original and canonical pins and changes only the six named regular-mode inputs and derived marker/control fields. Artwork staging can use separately reviewed replacements; publish re-derives from independent authority before publishing the exact checked staged controls. New artwork source and pixel pins require reviewed exact originals. A separately reviewed encoder migration may re-derive the canonical file pin and size from a known representation with the unchanged independently decoded pixel hash. Ordinary commands do not update a pin after admission fails.
- Draw only verified local artwork. Prefer current, then a labelled compatible earlier generation; without either, show the selected map as unavailable and link to Maps in Settings. An empty profile still gets the explicit first-run download choice. Marker refresh remains independent. Preparation v5 and the current vector codec and receipt format remain unchanged.

## Consequences

- Windows releases carry map download controls, not map artwork. The player starts the download and owns the resulting local files. Offline startup can draw a previously installed verified compatible map but cannot install a missing one.
- A future incompatible codec or preparation version needs a separately owner-approved change with a plan for offline players before shipping. This change does not add a compatibility reader.
- Current source pins and the archived exact-original proof stand. Cached canonical files make ongoing proof and reviewed encoder migrations possible without making an archive of original bytes a CI dependency.
- The owner's clean-profile first run and post-merge history purge stay separate. This change neither rewrites history nor starts a release. The runtime installer and art-free releases ship together.
- Reversal cost: medium before shipping. After release, download authority and compatibility of installed maps need an explicit migration.