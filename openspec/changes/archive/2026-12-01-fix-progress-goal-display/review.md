# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2 approved with changes. It had no Critical findings, and all eight Moderate findings (M1–M8) were marked as applied and rechecked. This round only rechecks a formatting edit to the M5 requirement in `specs/quest-tree/spec.md`.
- **Reviewer:** cross-model CLI (Claude Code 2.1.333, claude-opus-5-5), as recorded by Specwright. This recheck covers only the shortened requirement "The player can record Lightkeeper access in Progress".
- **Reviewed:**
  - From `openspec/changes/fix-progress-goal-display/`: `review.md` (round 2), `design.md` and `specs/quest-tree/spec.md`.
  - `openspec/schemas/specwright/templates/review.md`.
  - **Not re-read:** the proposal, the other three deltas, baseline specs and source files. Rounds 1 and 2 already confirmed their citations, and this edit changes none of them. The named skills (`dart-write-documentation`, `flutter-add-widget-test`) were not needed, because nothing here involves code, documentation comments or tests.
  - **No direct comparison:** `openspec/changes/fix-progress-goal-display/` is untracked, so there is no committed copy of the round-2 requirement text to compare against. Meaning was checked against the M5 sentence quoted in round 2, the round-2 line citations, and the intent recorded in `design.md` (C3, D2, D3, and Flow & State Gaps).
  - Bundled app data under `assets/` was not inspected.

## Findings

### Critical (blocking)

None.

### Moderate

**M1: The new register conflicted with the unchanged manual-progress clear requirement. Addressed (round 2).**

`specs/manual-progress/spec.md:21-37` adds a `## MODIFIED Requirements` entry for "Any value can be cleared to unknown".
- **Baseline kept:** The baseline text and both scenarios (`openspec/specs/manual-progress/spec.md:97-105`) are kept word for word.
- **New text:** The entry adds "The Lightkeeper access control SHALL be the exception: it SHALL offer no separate Clear action. Undo SHALL restore unset when the change had no earlier value."
- **New scenario:** "Access has no separate clear action" makes the rule testable.
- **Wording:** The wording differs from the round 1 sentence but means the same thing. The existing Undo requirement (Undo restores "the preceding value or unknown") already ensures that only an Undo whose preceding value was unset can return access to unset.
- **Design:** D2 (`design.md:35`) states "There is no separate Clear action."

**M2: D3 relied on a readback hold that only covers objectives today. Addressed (round 2).**

- **Design:** D3 (`design.md:43`) contains the required sentence word for word. It extends the objective readback hold at `manual_progress_controller.dart:687-691` to the player `lightkeeperAccess` register until the first read started after a successful append or compensation lands.
- **Spec:** `specs/quest-tree/spec.md:92-94` adds "Saved but not yet reread". Its THEN says "remain disabled; the previous value is not offered for another action". That is the same in substance as the required "not actionable" wording.
- **Round 3:** This scenario is still present and unchanged at `specs/quest-tree/spec.md:92-94`.

**M3: The specs framed the impact as Seasonal-only and did not cover the correction risk. Addressed (round 2).**

- **Proposal:** `## Why` (`proposal.md:5`) says every Lightkeeper flag in the committed regular, PvE and Seasonal catalogs is false, so all three modes show unavailable requirements.
- **Design:** Risks (`design.md:163`) records the effective-catalog correction risk and tells correction authors not to add a single affirmative flag without the mode's full set.
- **Spec:** `specs/quest-planning/spec.md:18-24` adds "Frozen catalogs lack affirmative data" and "A correction supplies the only affirmative flag" word for word.

**M4: The inspector's unavailable label could not be asserted, and it split the vocabulary. Addressed (round 2).**

- **Requirement:** In `specs/quest-tree/spec.md:12`, the tag reads "Lightkeeper: not checked" with a dashed border, not "Lightkeeper: not required". This matches the baseline wording for unknown flags (`openspec/specs/quest-tree/spec.md:293`).
- **Scenario:** In `specs/quest-tree/spec.md:23-25`, the "Lightkeeper requirements are unavailable" scenario asserts the same text.

**M5: The new control had no failure scenario. Addressed (round 2); the shortened requirement keeps the same meaning (round 3).**

- **Requirement (round 2):** `specs/quest-tree/spec.md:77` ends with "A failed access write or Undo SHALL show its reason in the goal and keep the previous value shown."
- **Scenario (round 2):** `specs/quest-tree/spec.md:96-98` adds "Access write fails".
- **Round 3, M5 sentence:** The last sentence of `specs/quest-tree/spec.md:77` is still exactly "A failed access write or Undo SHALL show its reason in the goal and keep the previous value shown." It matches the round-2 quote character for character.
- **Round 3, scenarios:** All five scenarios are still present, with the same titles and text:
  - "Set and undo access" (79-82)
  - "Unchecking is a manual value" (84-86)
  - "No readable current wipe" (88-90)
  - "Saved but not yet reread" (92-94)
  - "Access write fails" (96-98)

  The line numbers match the round-2 citations (84-86, 92-94, 96-98). This confirms that the edit stayed within the requirement paragraph on line 77.
- **Round 3, length:** The requirement paragraph is about 427 characters, which is under the 500-character cap.
- **Round 3, meaning:** Each sentence of the shortened paragraph still matches the design's recorded intent:
  - **"Saved values as player-entered, not verified"** matches C3's "not verified" (`design.md:68`).
  - **"The checkbox SHALL work without Lightkeeper requirement data when the mode's catalog and current progress are readable"** matches D3's "The checkbox remains available when the catalog is present but requirements are unavailable; keep the no-catalog view unchanged" (`design.md:43`).
  - **"The last manual change SHALL offer Undo and Redo"** matches D3's guarded Undo/Redo and the T2 transitions (`design.md:84-93`).
  - **"Access SHALL NOT change quest state or trader loyalty"** matches Flow & State Gaps (`design.md:149`) and C3's "does not add a loyalty row". The scenario line "Lightkeeper does not appear in the trader loyalty list" (82) still makes the no-loyalty-row rule testable.
  - **Not stated in the paragraph:** Disabling the control while progress is unreadable, stale or awaiting readback, and the explicit false that is distinct from unset. These are covered by the kept scenarios (84-94), which are normative. Round 2 also cited those scenarios, not the requirement paragraph, as where these obligations live.
  - **Result:** No obligation was weakened or dropped, and no new obligation was added.

**M6: The ADR-0053/ADR-0055 semantic change had no ADR. Addressed (round 2).**

- **Design:** `design.md:168` ("To record during apply") says ADR-0059 extends:
  - ADR-0041 with the manual-only access register and its downgrade behavior.
  - ADR-0053 and ADR-0055 so that Lightkeeper membership, not raw counts, is unchecked when the effective catalog has no affirmative flag.

  The architecture index is updated in the same task.
- **Number check:** Round 2 found that ADR 0059 did not yet exist in the repository, so the number was free.

**M7: An Important decision had been chosen by the agent. Addressed (round 2).**

- **Owner answer:** D2 (`design.md:39`) records "Chosen by: User, 2026-12-01: 'Approve, downgrades don't matter'".
- **Design:** The Decision summary row D2 (`design.md:57`) says "User, 2026-12-01".
- **Proposal:** S3 Reversal cost (`proposal.md:56`) reads "Medium; the entry persists, and older builds cannot read a wipe that contains it."

**M8: Carried-constraint destinations were missing or pointed at an unwritten ADR. Addressed (round 2).**

- **C2:** C2 (`design.md:67`) points to `spec: specs/local-progress/spec.md → Requirement: Progress values are independent typed registers`. That requirement exists in the local-progress delta (`specs/local-progress/spec.md:5-7`).
- **C4:** C4 (`design.md:69`) carries the fail-closed downgrade invariant with destination ADR 0059.
- **Round 3:** C3 (`design.md:68`) still names "Requirement: The player can record Lightkeeper access in Progress". The requirement heading at `specs/quest-tree/spec.md:75` is unchanged, so that destination still resolves.

### Suggestions

Items S-a to S-d were carried over from rounds 1 and 2. None of the suggestions are needed for this verdict.

- **S-a (applied):** `specs/quest-tree/spec.md:84-86` "Unchecking is a manual value" separates an explicit false from unset.
- **S-b (applied):** In the T2 caption (`design.md:84`), Redo is described and the diagram is labelled as example transitions. Redo edges were added at `design.md:89-90`.
- **S-c (applied):** The proposal Impact (`proposal.md:29`) says "adds a register tag". D2 says "named `lightkeeperAccess` register tag".
- **S-d (still open, optional):** Triage T4 (`design.md:10`) still says "a new named v1 event field". The T4 diagram caption (`design.md:112`) still says "One new field". A test map that states the limits of offline proof has not been added yet; it can be added during apply.
- **S-e (new, optional):** The MODIFIED requirement "Inspector shows the selected quest" (`specs/quest-tree/spec.md:12`) is about 640 characters, which is over the same 500-character cap.
  - If OpenSpec validation enforces that cap for this change, this paragraph will need the same treatment.
  - Shortening it would be an edit outside the required changes. It would need a recheck that keeps the M4 sentence about "Lightkeeper: not checked" with a dashed border, and all four scenarios, word for word.
  - This round did not run validation, as instructed, so whether the cap is enforced here is unconfirmed.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

Every item below was recorded in round 1 and checked as applied in round 2. Round 3 rechecked item 5 after the formatting-only shortening of its requirement and found it still applied with the same meaning. The edit did not affect the other items.

1. **(M1) Applied:** A MODIFIED entry for "Any value can be cleared to unknown" was added to `specs/manual-progress/spec.md`, with an access exception and a scenario. D2 states that access has no separate Clear action.
2. **(M2) Applied:** D3 now extends the readback hold to `lightkeeperAccess`. The quest-tree delta has the scenario "Saved but not yet reread".
3. **(M3) Applied:**
   - Proposal Why sentence.
   - Design Risks correction note.
   - Two quest-planning scenarios.
4. **(M4) Applied:** The inspector requirement and its scenario use "Lightkeeper: not checked" with a dashed border.
5. **(M5) Applied; rechecked in round 3:**
   - The shortened access requirement (`specs/quest-tree/spec.md:77`, about 427 characters) still ends with the exact failure sentence.
   - The scenario "Access write fails" and the other four access scenarios are unchanged.
6. **(M6) Applied:** The ADR-0059 scope now covers ADR-0041, ADR-0053 and ADR-0055, plus the architecture index.
7. **(M7) Applied:** The owner's answer on D2 is recorded with a date and quote. The summary row was updated, and the S3 Reversal cost was extended.
8. **(M8) Applied:** C2 was retargeted to the local-progress requirement, and the C4 fail-closed invariant was added with destination ADR 0059. The C3 destination still resolves after the round-3 edit.

CHANGES_APPLIED: yes

## Rebuttals

None. The author applied all eight required changes instead of rebutting any. Round 3's formatting-only edit introduced no rebuttal.