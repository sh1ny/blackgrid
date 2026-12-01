# 0057 - Quest corrections keep provisional identities after handoff

- Status: accepted
- Date: 2026-12-01 (change `add-quest-corrections`)
- Source: owner-approved decisions S1–S3, D1–D5 and FULL design review
- Extends: ADR-0042, ADR-0044, ADR-0053 and ADR-0055
- Supersedes: ADR-0041 only where it requires upstream-only catalog keys or restricts guarded Undo to one raw register

## Context and problem

The upstream catalog can lag behind the game. A bundled correction can fill a gap, but a player may record quest progress before the official ID is known. Users can also skip releases, so dropping the old key when the upstream data catches up can hide their recorded state.

## Decision

- Keep owner-entered task-screen facts in a versioned, mode-scoped bundled file. Each active row has an observation date and game version, and a stable key in the reserved `local-quest:` namespace. The quest view applies corrections to both cached and fresh source snapshots. Keep the upstream snapshot, item requirements, advice, timers and spoken reminders on their existing upstream and raw progress inputs.
- Keep an existing quest at its official ID when correcting it. For missing quests, use a unique English title and trader in that mode, narrowed by a known faction when supplied, or an explicit official ID. An ambiguous match does not bind progress or add a third copy. When the owner removes a caught-up missing row, retain only the mode and identity pair; do not expire or reuse that key. The offline checks guard separate caps for active and retired rows and the total size, with a warning before a cap is reached.
- The quest projection reads both task-state registers using the existing ledger comparator. Original events retain their IDs, times, targets and provenance. New manual writes use the official ID after handoff. Guarded Undo compares both heads and chooses their greatest strict predecessor in the append transaction; it writes the compensation at the official ID with the original event link. Redo uses the same joined winner and the existing time floor. If the pair changes while either action waits in the progress queue, cancel the write and report a conflict. Do not infer objective identity matches.

## Consequences

The database schema and event encoding do not change. Scoped progress history remains readable under its original keys. The retired list must continue to ship so releases that omit the active entry can still join the history. A provisional completion can appear in Quests before keep/sell uses a state recorded at the official ID. Sources and local observations remain separately identifiable; a bad local file cannot make the source catalog unavailable.
