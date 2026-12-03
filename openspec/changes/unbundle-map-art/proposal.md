# Proposal

## Why

M12 moves map artwork out of Targrid's repository and releases now that players can download it on their PC. This change proves the release is art-free, makes CI reproduce the pack from pinned cached sources, and explains the download in the README and third-party notices.

## What Changes

- Mark the active pack's artwork as downloaded. Retain the reviewed source, pixel and output hashes and the metadata needed to prepare all 13 maps. Remove artwork, compiler intermediates, source copies and alpha witnesses from the tracked pack and Flutter assets.
- Remove tracked screenshots that show map artwork; keep the Scanner and art-free interface evidence.
- Make `maps:check`, `maps:rebuild` and `maps:artwork:refresh` use a verified pinned source cache. The tools and the app apply the same admission rules. Hosted Windows CI restores and saves the cache, but proves the bytes independently of the cache key.
- Remove the bundled artwork fallback. First run still asks before downloading, verified local maps remain usable, and a map with no usable artwork points players to Maps in Settings.
- Make `bundle:check` reject shipped map artwork and preserve the metadata the first-run download needs. Update the README and `THIRD_PARTY_NOTICES.md`.
- Keep the owner's clean-profile check and history purge at milestone close. This change neither rewrites history nor starts a release. The prior runtime installation change and this change ship together.

## Capabilities

### Modified Capabilities

- `prepared-map-packs`: art-free pack format, pinned source acquisition and reproduction, reviewed staging, and local-only artwork selection.
- `runtime-map-artwork`: release-mode proof from pinned caches and honest availability without a bundled fallback.
- `runtime-map-data`: keep marker fallback separate from unavailable artwork.
- `release-bundle-integrity`: reject map artwork while requiring the download plan.
- `settings-page`: describe failures with earlier local artwork and with no usable artwork.

## Impact

Map preparation and publication commands, runtime map loading, hosted CI and release bundle verification. No change to marker attribution, player consent, artwork geometry or the existing local installation format. A new ADR updates the decisions in ADR-0024, ADR-0025, ADR-0033, ADR-0034 and ADR-0062.

## Decision Making

DECISION_MAKING: important

Source: setting

### S1. Complete the cutover without rewriting history or releasing

- Choice: Remove art from the tracked working tree and the distributable bundle in this change, and remove the app's bundled fallback. Leave the first-run owner check, post-merge purge and release to the owner.
- Rejected: Keep a compatibility art bundle or combine this change with a release or history rewrite.
- Reversal cost: High after publishing or rewriting; a distributed copy cannot be recalled.
- Important: yes — player availability, distribution and release boundary.
- Chosen by: user (owner approval relayed through Orca).

## Branch gate

Orca created and checked out `feat/unbundle-map-art` in advance, so the standard clean-main gate could not create it here. OpenSpec resolved its planning root to this same worktree with no active changes. The pinned Specwright 0.39.1 binary (interface 3) confirmed that the assigned branch was clean at `7b27fabb`, equal to fetched `origin/main`. Local `main` was older (`31771c52`); neither main ref contained this change's archive. No shared configuration, bootstrap or branch switch was needed.

## Release Notes

Targrid no longer ships map artwork. On first run, choose Download maps to get the reviewed artwork from tarkov.dev and GitHub. Downloaded maps stay on your PC, and you can retry in Settings → Maps if a map is unavailable.

### Changed

- Windows releases carry the map download instructions and verification data, not the artwork itself.
