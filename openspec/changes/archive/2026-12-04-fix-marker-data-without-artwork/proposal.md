# Proposal

## Why

On a new profile, Targrid treats missing map pictures as missing map data. This v0.12.0 release blocker affects M12’s clean-profile download check: markers should be ready when the first map opens, without a restart or a mode change. The owner’s full clean-profile download check stays at milestone close; this change adds offline coverage for marker data and the artwork handoff.

## What Changes

- Load cached markers and allow automatic and manual map-data refresh for a known mode when prepared metadata loads, even if the selected map has no artwork.
- When the first verified artwork for the selected map is installed, show the current mode’s markers without restarting, switching modes, or making a marker refresh request just because artwork was installed.
- Keep the existing unavailable state for a missing or failed prepared metadata pack. Changes to downloads, artwork verification, and other review findings are outside this release fix; unrelated findings go to GitHub issues.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `runtime-map-data`: Specify marker-data availability before artwork is installed and continuity when it becomes available.

## Impact

App service wiring and offline service tests. No changes to APIs, dependencies, storage format, download pins, or release version.

The Orca worktree already held `bugfix/fix-marker-data-without-artwork`, so the clean-main branch creation check was performed manually before scaffolding: the branch was clean at `eaf77c40`, equal to local and fetched `main`, and neither main ref contained an archive of this change. The pinned Specwright `0.39.1` reported interface 3.

## Decision Making

DECISION_MAKING: important

Source: setting

### S1: Keep marker data independent of artwork

- **Choice:** Fix marker-data admission and same-mode handoff only.
- **Rejected:** Wait until Download maps completes to start map-data refresh. That keeps the broken default path and couples independent actions.
- **Reversal cost:** Low; no stored format or interface changes.
- **Important:** Yes; changes what players see and when Refresh map data is available.
- **Chosen by:** user

## Release Notes

Map marker data is available before the first map download finishes.

### Fixed

- Targrid loads saved markers and checks for updates without waiting for map pictures. When a map finishes downloading, it uses the markers for your current mode without a restart.
