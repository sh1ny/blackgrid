# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 returned APPROVE_WITH_CHANGES with six Moderate findings (M1–M6) and six Required Changes. They covered: Undo/Redo pair freshness, a consumer table for readers of the effective view, advice after the handoff, how retired rows grow against the row cap, the key byte budget, and a THEN in the unusable-catalog scenario that could not be tested.
- **Reviewer:** cross-model CLI (claude, read-only, Opus 5.5)
- **Reviewed:** Round 1 `openspec/changes/add-quest-corrections/review.md`. Current `proposal.md`, `design.md`, `specs/task-catalog/spec.md`, `specs/manual-progress/spec.md` and `specs/local-progress/spec.md`. Schema `openspec/schemas/specwright/schema.yaml` (review artifact) and `openspec/schemas/specwright/templates/review.md`. Source checked against re-cited claims: `lib/domain/local_progress.dart:1-30,255-279,385-409` (identity token limit and where it is applied to `target.id`), and `lib/domain/alert_rules.dart:94,140-144` (raw task state and raw-catalog restartability in reminders). This round checks only the Required Changes; no new full review was run. All files opened are under `openspec/` or `lib/`. No ignored, untracked, outside or symlinked path was opened. No shell was used, so `git ls-files` was not run.

## Findings

### Critical (blocking)

None.

### Moderate

None. Each Round 1 Required Change was checked against the current artifacts:

**RC1 (M1): addressed.**
- `design.md` Flow & State Gaps → Publication and queuing, 4th bullet:
  - The effective pair, including none, is captured with the shown Undo or Redo action.
  - Undo and Redo "resolve the pair again at queue entry after the scope fence". "If it differs, return `ProgressUndoConflict` without a write". Only the current pair is passed to ledger Undo.
- D5 records the owner's choice (conflict, not a silent drop), and the summary row matches. C7 carries the invariant to the manual-progress requirement.
- The local-progress requirement now says "The caller SHALL supply only its mode's current accepted pair". Scenario 1 says "supplies the mode's currently accepted quest identity pair".
- The stale-pair scenario "The identity pair was withdrawn before the undo ran" is in the manual-progress delta, where queuing is owned. It covers both a changed pair and a pair that is no longer accepted, with "reports a conflict and appends no event under either key".

**RC2 (M2): addressed.**
- D3 now has a reader table:
  - Manual progress, Quest Tree, suggestions and goals, checklist, and the marker filter read the effective view and joined task-state winners.
  - Spoken quest-item, failed-task and air-filter reminders read the raw snapshot and raw progress.
  - Keep/sell (`DecisionEngine`), item requirements and raid timers read raw data.
- The T1 diagram matches: `E` takes the effective view and `H` takes the raw snapshot plus raw winners.
- The D3 summary row says "advice, timers and spoken reminders stay raw".
- The owner chose raw spoken reminders. This is recorded as deliberate gap C5, and pinned by the task-catalog scenario "Spoken quest reminders do not use joined state".
- The design's claim that the failed-task reminder reads restartability from the raw catalog matches `lib/domain/alert_rules.dart:140-144`. Quest items reading raw state matches `lib/domain/alert_rules.dart:94`.

**RC3 (M3): addressed.**
- The scenario "Advice keeps raw task state after a handoff" is under the task-catalog requirement "Quest corrections change the quest view without changing its source snapshot", worded as required.
- C5 is a deliberate gap with one destination, that requirement.
- Risks / Trade-offs has the line about the visible mismatch that errs toward Keep.

**RC4 (M4): addressed.**
- Resource Bounds now caps active rows at 256 and, separately, retired rows at 4,096, under a 1 MiB file cap.
- An offline repository test rejects an asset over any cap and warns at 80%. Retired mappings are never trimmed to meet a cap.
- D4 records the owner's choice to keep mappings forever with checked caps. C3 carries the policy to ADR 0057.

**RC5 (M5): addressed.**
- File and matching, bullet 1, limits slugs to 1–96 lowercase ASCII letters, digits or hyphens, starting and ending with a letter or digit. Keys that break this are structural errors.
- The 207-byte worst case checks out: 12 bytes for `local-quest:`, plus 96, plus 1 for the slash, plus 96, plus 2 quotes. That is within `progressIdentityTokenLimit = 256` (`lib/domain/local_progress.dart:11-12`), and `validateIdentity` is applied to `event.target.id` (`lib/domain/local_progress.dart:264-265,399`).
- C6 has one destination, the new requirement "Correction keys fit the progress ledger". That requirement has a happy-path scenario and the failure scenario "A correction key exceeds the slug limit".

**RC6 (M6): addressed.** The THEN of "The upstream task catalog is not usable" now matches the required wording exactly. The design's publication bullet agrees: "An absent task block with applicable corrections leaves the quest view unavailable and reports why".

### Suggestions

**G1.** `specs/local-progress/spec.md` ("Quest identity handoff preserves transactional undo") opens with "A guarded task-state undo MAY identify…". The schema asks for SHALL/MUST in normative text. A wording such as "The store SHALL accept a guarded task-state undo that identifies…" would keep the optional pair while staying normative. This is not a Round 1 Required Change and does not affect the verdict.

**Note:** Round 1's G3 has been settled by the new provenance scenario "An example is not a production correction". The zero-production-rows check is left to release evidence (`design.md` File and matching, objective bullet) rather than a permanent guard, which is consistent with S1 and C1.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. RC1 (M1), Undo/Redo pair resolved at queue entry, with a conflict when it is stale: **addressed** (`design.md` Publication and queuing, bullet 4; D5; C7; `specs/local-progress/spec.md` requirement text and scenario 1; `specs/manual-progress/spec.md` "The identity pair was withdrawn before the undo ran").
2. RC2 (M2), consumer table and alerts choice: **addressed** (D3 table, T1 diagram, D3 summary row, C5, task-catalog "Spoken quest reminders do not use joined state").
3. RC3 (M3), advice after the handoff: **addressed** (task-catalog "Advice keeps raw task state after a handoff", C5, Risks / Trade-offs line 4).
4. RC4 (M4), retired-row growth policy and checked caps: **addressed** (Resource Bounds, "Bundled JSON and parser" row; D4; C3).
5. RC5 (M5), key length, character set and byte budget: **addressed** (File and matching, bullet 1; C6; task-catalog "Correction keys fit the progress ledger" and its failure scenario).
6. RC6 (M6), a THEN that can be tested for the unusable task catalog: **addressed** (`specs/task-catalog/spec.md`, scenario "The upstream task catalog is not usable").

CHANGES_APPLIED: yes

## Rebuttals

None.