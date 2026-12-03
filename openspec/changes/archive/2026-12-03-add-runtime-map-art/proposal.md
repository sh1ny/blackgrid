# Proposal

## Why

M12 moves map preparation onto the player's PC before Targrid stops shipping map artwork. This change proves the download limits and last-good behavior offline, and proves release-mode preparation for all 13 maps. Original sources reproduce the committed hashes; re-encoded PNGs with the same reviewed pixels produce pinned canonical PNGs. The owner checks first run on a clean profile at milestone close, after the bundle no longer contains artwork; it is not an apply or archive task here.

## What Changes

- Download only SHA-256-pinned map sources from tarkov.dev and GitHub, without redirects and within per-file and total size limits. Reuse the bounded HTTP download code from `harden-catalog-download`. Accept a differently encoded PNG only if its canonical pixels match the reviewed pin; never accept changed visible pixels.
- Prepare maps off the UI isolate using the same artwork normalization and vector compilation as the offline tools. Check the prepared output before making it available. Labs, Icebreaker and Labyrinth use the same install path as the other maps.
- Cache verified sources and store prepared generations on disk. Make each map usable when it is ready, and keep the previous map usable until its replacement is complete. Keep the existing bundled maps usable when nothing has been downloaded.
- Add a Maps section to Settings and a one-click first-run download prompt that names the hosts. Show progress per map and explain what is still usable after a failed download.
- Add an ADR amending the artwork preparation and loading boundaries in ADR-0005, ADR-0033 and ADR-0035. Leave live marker refresh independent of artwork downloads.

## Capabilities

### New Capabilities

- `runtime-map-artwork`: explicit acquisition, verified local preparation, and per-map availability for map artwork.

### Modified Capabilities

- `prepared-map-packs`: accept verified file-backed artwork without changing the existing committed pack format or offline validation.
- `runtime-map-data`: keep the regular marker fallback and the pack-load error distinct when artwork can come from disk.
- `settings-page`: make the Maps section the home for artwork downloads, their progress and the existing marker-filter setting.

## Impact

Map preparation and loading, local profile storage, app startup, and Settings. The artwork compiler and its normalization dependencies become app dependencies. This change does not remove any artwork, add a pack-format marker, change `maps:*` or CI tooling, enforce an art-free bundle, or change `THIRD_PARTY_NOTICES.md`. `unbundle-map-art` handles those changes. No release ships between the two changes.

## Decision Making

DECISION_MAKING: important

Source: setting

### S1. Keep the bundled maps until the app can install their replacements

- Choice: Land runtime installation and verification first, preserve bundled availability in this change, and ship both M12 map changes in one release.
- Rejected: Remove bundled artwork in the same change or release runtime installation separately.
- Reversal cost: High after shipping; an incomplete installer could leave players without maps.
- Important: yes — affects offline map availability and release order.
- Chosen by: user (dispatch scope).

### S2. Download only with a player's action

- Choice: Offer a first-run download and a Maps action in Settings. Name the hosts before the request and report progress for each map. Keep live marker refresh separate.
- Rejected: Start artwork downloads automatically or tie them to the live marker refresh.
- Reversal cost: Medium; the download action and consent boundary are visible to players.
- Important: yes — changes behavior players see and controls when network requests start.
- Chosen by: user (dispatch scope).

## Branch gate

Orca created and checked out `feat/add-runtime-map-art` in advance, so the standard clean-main gate could not create the branch here. The pinned Specwright 0.39.1 binary (interface 3) confirmed the assigned worktree was clean at `31771c52`, equal to local and fetched `main`. Neither main ref had an archive for this change. OpenSpec resolved its planning root to this worktree and listed no active changes before scaffolding.

## Release Notes

Targrid can download map artwork from tarkov.dev and GitHub and prepare it on your PC. Each map is ready to use as soon as it finishes, and you can keep using your existing maps while replacements are being prepared.

### Added

- The Maps section in Settings shows download progress for each map, including Labs, Icebreaker and Labyrinth.
