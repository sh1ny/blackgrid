# Fix map compatibility qualification timeouts

## Why

Targrid's v0.12.0 release preparation stopped twice on Windows when the map compatibility test reached its two-minute timeout without failing a compatibility assertion ([#206](https://github.com/sh1ny/targrid/issues/206)). This M12 release fix keeps the offline proof that reviewed map inputs reproduce the pack and that pending configuration does not change the active baseline.

## What Changes

- Build a smaller frozen fixture for the compatibility test. Keep its check, default rebuild, and six-source metadata renewal on the real preparation and validation paths.
- Remove unused setup builds from qualification tests that share this fixture cost. Use the existing generous rebuild hang guard for tests that do equivalent work under the two-minute tag limit.
- File work beyond #206 separately. Do not retry or skip tests, relax validation, change shipped packs, or bump the release version.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The frozen-input and metadata preservation requirements in `prepared-map-packs` are unchanged.

## Impact

Test code and fixtures only. No app, pack format, dependency, or live-game change.

The pinned Specwright 0.39.1 binary (interface 3) reported a clean checkout on Orca's pre-created `bugfix/fix-compat-test-timeout` branch, so the ordinary on-main/create-branch gate did not apply. The manual gate confirmed HEAD, local main and fetched origin/main at `c2703506`, the same code and planning checkout, and no archived change of this name. No other worktree or tool installation was changed.

## Decision Making

DECISION_MAKING: important
- **Source:** setting

### S1: Limit the release fix to #206

- **Choice:** Preserve the existing checks, right-size the fixture, and use generous hang guards only for equivalent qualification work on the two-minute budget.
- **Rejected:** A timeout-only fix would keep paying for setup the tests do not use. Qualification changes outside the shared cost belong in separate issues.
- **Reversal cost:** low
- **Important:** no; test-only scope, with no change to the pack contract.
- **Chosen by:** user

## Release Notes

The Windows release checks now build a smaller map fixture while keeping the same compatibility and metadata checks.

### Fixed

- Map compatibility tests could time out on slower Windows machines and stop release preparation (#206).
