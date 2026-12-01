# Review

## Metadata

- **Round:** 2 (a recheck of the four Required Changes only)
- **Prior round:** Round 1 returned APPROVE_WITH_CHANGES with 4 Moderate findings: live copy grouping, the scope for raid-lifecycle and alerts, the backend line shape in A1, and the push-gate scenario and its bound. CHANGES_APPLIED was no.
- **Reviewer:** fresh-context reviewer (Claude Agent SDK, claude-opus-5-5), not the authoring context
- **Reviewed:** 
  - The change: `openspec/changes/fix-backend-task-messages/{review.md,proposal.md,design.md,specs/game-log-input/spec.md,specs/raid-lifecycle/spec.md,specs/task-log-progress/spec.md}`, the template `openspec/schemas/specwright/templates/review.md`, and `AGENTS.md`.
  - Source: `lib/application/raid_lifecycle_controller.dart:25-106`, `lib/application/alerts_controller.dart:395-439`, `lib/data/game_log/game_log_parsers.dart:120-179` and `lib/data/game_log/log_file_tail.dart:80-99` (the 64 KiB `maxLineBytes` that A1 cites).
  - Baseline specs: matching lines found by search in `openspec/specs/{audio-alerts,raid-lifecycle,game-log-input,task-log-progress}/spec.md`, to confirm that the alert behaviour is unchanged.
  - Not read: no commands were run, no external or private logs were opened, and A1's investigation evidence was not opened. The four named skills were not opened. They cover how the Dart is written, and this recheck covers only the design text.

## Findings

### Critical (blocking)

None.

### Moderate

1. **The live path did not say where copies are grouped.** Resolved.
   - D2 now has a "Live interface" paragraph. During one `SessionLogBatch`, `RaidLifecycleController._onBatch` collects the attributed task observations. At the end of the batch it publishes a separate task-progress batch to `TaskLogProgressController`.
   - That controller calls the same grouping function as the one-shot read. It queues the whole grouped batch before it writes any single task. So on the first bind after the upgrade, the push copy checks for its exact legacy event and seeds the receipt before any backend copy can be appended.
   - The State & Ownership row "Attributed copy groups" names the owner. Flow & State Gaps gives the dispatch order: copies of one message share a slot at their first observation, and unrelated groups stay in the order they were seen.
   - The task-log-progress delta modifies "Live task messages are recorded as they are read". Unrelated notifications keep publication order, and copies of one notification are considered together. The new scenario "First upgraded live read finds a prior push event" is the one Required Change 1 asked for.
   - This fits the code. `_onBatch` already builds the whole batch's output before it notifies listeners and publishes (`raid_lifecycle_controller.dart:45-51,91-93`), so publishing a second batch at the end of the batch adds no new ordering point.

2. **The scope left out the raid-lifecycle and alert behaviour that backend tasks would change.** Resolved by keeping the reminder push-only. Audio behaviour does not change.
   - The proposal now lists `raid-lifecycle` under Modified Capabilities. Its What Changes section says the **Restart failed tasks** reminder stays push-only, and Impact names the handoff from lifecycle to progress.
   - The raid-lifecycle delta changes "Each task message is published once with its mode" in three ways:
     - only push task events publish a transition;
     - progress gets the attributed observations from both logs, grouped by read;
     - backend observations "SHALL NOT appear in the transition stream used by alerts".
   - The scenario "Only the push copy can trigger a reminder" covers the case from round 1: a backend failure is read first, and its push mirror arrives on a later poll. The scenario "Backend failure has no push copy" answers the open question. A backend-only failure updates progress and does not arm the reminder.
   - D4 and C6 record the effect on `AlertsController` and point to the delta.
   - Why the reminder plays at most once: `_taskFailed` deduplicates on `(failedTasks, transition.id)` (`alerts_controller.dart:404-410`). The only task transitions that reach it are push records, and a push record keeps the same physical ID on every re-read. A failure seen in both logs on different polls therefore gives `_taskFailed` one ID, and the reminder can play once at most.
   - The release path in `_releaseFailedTasks` (`:425-431`) is not touched.
   - **Why no audio-alerts delta is needed.** In the baseline audio-alerts spec, the failed-tasks scenarios (`openspec/specs/audio-alerts/spec.md:138-152`) describe task failures as they reach alerts. The source of those failures, the public transition stream, does not change. Round 1's Required Change asked for an audio-alerts delta only because backend failures would have reached alerts. Under D4 they do not, so that part of the Required Change no longer applies (see Rebuttals).

3. **A1 did not give the backend `new_message` line shape.** Resolved.
   - A1 now states the shape:
     - one JSON array follows `new_message` on the timestamped header line;
     - there are no continuation lines;
     - the line fits the existing 64 KiB cap, which matches `maxLineBytes = 65536` at `log_file_tail.dart:90`;
     - `_id`, the numeric `type` and `templateId` are read from the `message` map of the single object in the array.
   - A1 gives a synthetic example with invented IDs and no owner log bodies.
   - C3 now says "subject to A1" and no longer states the shape as a fact.
   - The game-log-input scenario "Backend finish text disagrees with type" contains the synthetic line, so its WHEN clause can be tested. Type 12 maps to finished, as in the existing push decoder (`game_log_parsers.dart:154-156`).
   - **The stop if A1 turns out wrong.** A1 says to verify the backend shape and the shared inner ID "before implementing D1–D3". The Mechanism Ledger names "a supported backend format needing distinct framing" as the evidence that would reverse the "no new framing" choice. That is enough of a gate. If the real format differs, design.md and the specs must be edited, and under the template such edits void this verdict and need a new review.
   - As instructed, this review checks the shape as written and does not check the owner's files.

4. **The rule that holds backend tasks until push is read had no scenario and no stated bound.** Resolved.
   - Under "A task notification found in both logs is recorded once", the task-log-progress delta adds the scenario "The initial live push snapshot cannot be read". It is the scenario Required Change 4 asked for: the "Raid logs:" line reports the failure, and the backend copy is not recorded before the push snapshot is read, nor appended as a duplicate afterwards.
   - The "Live deferral" bounds row now says three things:
     - backend tasks are held while either the application gate or the initial push gate is closed;
     - held tasks are released after the first read that satisfies both gates, and discarded when the source resets;
     - memory grows only with withheld tasks, not with chat or raid traffic.
   - It also says a push log that stays unreadable can hold backend tasks indefinitely, and that the "Raid logs:" line shows why.
   - D1 adds that a push file that is truly absent does not block release, which matches the baseline scenario "Missing push-notifications log".

### Suggestions

1. **Make D3's rejected alternative stronger.** Addressed. D3's "Rejected" text now explains why a message-keyed ID plus a check for the legacy ID falls short: it cannot keep the first-recorded choice across a mode change or a new wipe.
2. **Protect the literal `backend` in event IDs.** Addressed by C5, whose destination is ADR 0059.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

All four Required Changes from round 1 are met. Required Change 2 is met in a different way: the push-only reminder decision (D4, C6 and the raid-lifecycle delta) replaces the audio-alerts delta. No new required changes.

1. Met: design.md D2 "Live interface", State & Ownership, Flow & State Gaps. specs/task-log-progress MODIFIED "Live task messages are recorded as they are read" with the scenario "First upgraded live read finds a prior push event".
2. Met: proposal.md Modified Capabilities, What Changes and Impact. design.md D4 and C6. specs/raid-lifecycle MODIFIED "Each task message is published once with its mode" with the scenarios "Only the push copy can trigger a reminder" and "Backend failure has no push copy". No audio-alerts delta is needed because alert behaviour is unchanged.
3. Met: design.md A1 (line shape, line cap, how fields are read, synthetic example, verify before implementing) and C3 ("subject to A1"). The synthetic line is in specs/game-log-input "Backend finish text disagrees with type".
4. Met: specs/task-log-progress scenario "The initial live push snapshot cannot be read" and the design.md Resource Bounds "Live deferral" row.

CHANGES_APPLIED: yes

## Rebuttals

- **Finding 1:** fixed (design.md D2 "Live interface"; task-log-progress MODIFIED requirement and its scenario).
- **Finding 2:** fixed through a scope decision. The reminder stays push-only, and the raid-lifecycle delta documents the split between the alert stream and the progress batch, including mirrors read on a later poll (design.md D4, C6). The author's position is that the audio-alerts delta and the dedup on `(folder, message ID)` are not needed, because backend observations never reach `AlertsController`. **Accepted by reviewer:** the baseline audio-alerts behaviour is unchanged, and the push record ID that `_taskFailed` deduplicates on stays stable across polls.
- **Finding 3:** fixed (design.md A1, C3; game-log-input scenario).
- **Finding 4:** fixed (task-log-progress scenario; design.md Resource Bounds "Live deferral").