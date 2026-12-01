# Proposal

## Why

Targrid misses quest updates written only to the backend log. This blocks M11’s owner comparison of the quest tree with the in-game quest list; the owner will make that comparison at milestone close after replaying the retained logs into the current wipe.

## What Changes

- Read backend quest starts, failures and finishes live and in **Replay game logs** and startup catch-up.
- Record a notification seen in both logs once, even if its second copy arrives on a later read or after restart. Keep existing push event IDs, times and history.
- Use complete same-folder mode evidence for both sources without delaying raid exits.
- Keep the **Restart failed tasks** reminder push-only. Backend-only failures update progress without playing a new reminder.
- Correct the backend-log description in a decision that partly supersedes ADR-0030. Do not change flea-sale handling, infer unlogged completions, or identify or alias unmatched quest IDs.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `game-log-input`: Decode task notifications from the backend and use the same snapshot attribution for both task sources.
- `raid-lifecycle`: Deliver backend task observations to progress without adding them to the raid transition stream that drives alerts.
- `task-log-progress`: Recognize both copies as one notification without rewriting durable progress.

## Impact

Session log parsing, live and one-shot reads, the lifecycle-to-progress handoff, and the task-progress ledger write path. No new settings, catalog changes or game-process access.

## Decision Making

DECISION_MAKING: important

Source: setting

- **S1 — When to read backend task messages.** Choice: live and replay/catch-up. Rejected: replay only or hand entry. Reversal cost: medium. Important: yes (visible behavior). Chosen by: user.
- **S2 — Delivery.** Choice: before M11 closes. Rejected: defer. Reversal cost: low. Important: yes (M11 acceptance). Chosen by: user.
- **S3 — Recovery scope.** Choice: use only recorded types, task IDs and shared message identity; preserve current wipe history. Rejected: match by trader or timing, name or alias unmatched IDs, or infer Building Foundations. Reversal cost: high. Important: yes (immutable history). Chosen by: user.

## Release Notes

Targrid now picks up quest updates that the game writes only to the backend log. Use **Settings > Local progress > Replay game logs** to fill gaps in your current wipe from the logs you still have.

### Fixed

- Quest starts, failures and finishes from the backend log count live and on replay. A notification written to both logs counts once.
