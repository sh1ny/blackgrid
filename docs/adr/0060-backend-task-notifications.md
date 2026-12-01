# 0060 - Backend and push task messages share one recorded notification

- Status: accepted
- Date: 2026-12-01
- Source: `fix-backend-task-messages` (design D1–D4)
- Supersedes: ADR-0030's assertion that the backend log has no notification bodies, and ADR-0045's push-only task gate. Extends ADR-0044; the original push event identity and immutable history remain in force.

## Context and problem

The backend log contains single-line `WebSocketSharp - message received: NOTIFICATION <id> new_message [...]` records with JSON bodies. A backend task message can be the only evidence for a quest state, or its push mirror can arrive later. The same notification carries the same inner `message._id` in both sources; the headers can have different times. Legacy progress events contain physical push identities but no message ID.

## Decision

- Read identified task messages from both logs, live and on one-shot replay. Use numeric `message.type` (10 started, 11 failed, 12 finished) and the first word of `templateId`. Do not infer identity or state from the trader, text or header time. Flea sales and the failed-tasks reminder stay push-only.
- Both task sources require a complete, later application snapshot. For the live folder's first read, an available initial push snapshot must be read before releasing backend tasks so a temporary read error cannot bypass legacy push history. Binary raid exits do not wait for either task gate. Mode comes from the task copy's own log time and its session folder, never another folder or the app selection.
- Match copies by `(session folder, message._id)`. When both eligible copies first arrive in the same read, use the push copy's record identity and timestamp. Once an event is saved, a later mirror does not change it, its attributed mode or its wipe revision. Reuse that selection if the same notification is eligible for a fresh cycle of the recorded mode. Different message IDs remain distinct even at the same time.
- Keep `log1|<cycle>|<folder>|pushNotifications|<offset>` exactly as before. Use `log1|<cycle>|<folder>|backend|<offset>` for a selected backend record. The two file names in IDs are fixed literals, independent of enum names. Push messages without a usable shared message ID retain their physical-record identity. Existing push events seed the association when their exact record is re-read; deleted source bytes cannot be reconstructed by inference.
- Add a SQLite receipt keyed by `(folder, message ID)` and linked to its first immutable event. Commit the receipt and event together; seeding a receipt for an exact legacy event does not change the ledger or its revision. No existing event bodies, heads or cycles are migrated to a new format.

## Consequences

Settings > Local progress > Replay game logs can restore missing tasks from retained logs into the current wipe without duplicating mirrors. Older recovered evidence remains in history without overriding newer events. Missing log evidence is still unknown. The reader retains the framing caps, file-only access and existing raid exit behavior.
