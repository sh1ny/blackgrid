# Review

## Metadata

- **Round:** 8
- **Prior round:** Rounds 1–7 returned REVISE. Rounds 1–6 addressed write ordering, failure visibility, and UI contracts. Round 7 confirmed the Retry and store-error fixes, but found that the shared failure check suppressed a failed first append after it created a wipe.
- **Reviewer:** Fresh-context `omp` reviewer (`gpt-6.2-sol`).
- **Reviewed:** Proposal, FULL design, round-7 review, four spec deltas and applicable baselines, mockup HTML and JavaScript, archived quest-graph design, quest-planning spec, ADRs 0039/0041/0046/0053, architecture, Ember X1–X14, M11 roadmap, project rules and skills, and cited source and test ranges. Only the round-8 changes affect the verdict.
- **Audit limits:** Used the supplied Git tracking and symlink audit. Owner item 195 was not independently resolved because `openspec context --json` was unavailable. No files changed, tests run, or apps launched.

## Findings

### Critical (blocking)

None.

### Moderate

None. Round 7 Moderate 1 is resolved.

`design.md:312` now checks the failed outcome’s `WriteScope` before publishing to `_failures`. The access layer publishes W1 before attempting the first append (`lib/application/task_log_progress_controller.dart:445-460,608-627`). If that append fails without a scope change, the outcome names W1, so the failure is current even while the first read is held. The outcome keeps the submitted mode and epoch, so a PvP → PvE → PvP round trip still suppresses a late failure. Admission and queue checks still use the original fence.

Case 6 (`design.md:379`) now checks `failure(target)` while W1’s first read is held, before Retry clears the previous failure. This catches the round-7 defect even if Quests correctly shows its own failure mark. Case 6c still checks that a late failure after a mode round trip reaches neither Quests nor Settings. The Impact sentence (`proposal.md:41`) now distinguishes the committed scope, the failed write’s scope, and a dropped outcome.

### Suggestions

#### Builder notes (out of round-8 scope)

- Reconcile `specs/quest-tree/spec.md:118`, which reserves Ember outlines for selection and focus, with the design’s Ember Thread borders on unselected path nodes.
- Clarify that switching to a trader with no reward matches retains scroll offsets only within the new canvas’s scroll extents.

## Verdict

VERDICT: APPROVE

## Required Changes

None.

CHANGES_APPLIED: n/a

## Rebuttals

None recorded for this round.