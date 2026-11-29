# Proposal

## Why

Alerts accept future-dated log events, while screenshot cleanup rejects them. M10 change 7 follows the owner's 2026-11-28 decision that a future log time is not fresh, and ADR-0048 D8's decision to share the alerts rule. This change advances no M10 exit criterion.

## What Changes

- Reject log times after the current clock reading; keep the inclusive 30-second freshness window.
- Use that same rule for screenshot cleanup, without changing which timestamp is used or which screenshots are eligible.
- Leave timers, log parsing, live-raid admission and map behavior unchanged.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `audio-alerts`: future log events do not fire alerts.
- `screenshot-cleanup`: make the shared freshness rule explicit; existing cleanup behavior stays the same.

## Impact

The alerts domain rule, screenshot cleanup controller and their offline tests. No settings, dependencies or native code change.

## Decision Making

DECISION_MAKING: important
Source: setting

- **S1 — Future log times.** Choice: reject them for alerts and cleanup. Rejected: accept future log times as alerts did before. Reversal cost: low. Important: yes (changes when alerts play). Chosen by: user.

## Branch gate

Orca had already created `feat/fix-future-log-freshness`. The pinned Specwright 0.39.1 gate found a clean worktree on that branch, not on `main`. The repo-local worktree was fast-forwarded to fetched `origin/main` (`060cbe37`), with no branch-only commits or same-named archive, before scaffolding the change.

## Release Notes

Alerts now ignore log events dated in the future.

### Fixed

- Alerts no longer play for log events with timestamps ahead of the PC clock.
