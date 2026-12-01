# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2 returned APPROVE_WITH_CHANGES with no Critical, five Moderates (M-1 to M-5), two Suggestions and six Required Changes. Round 1 returned REVISE on C-1 (acceptance locks against the frozen pick-one groups); C-1 was fixed in round 2.
- **Reviewer:** cross-model CLI (Claude)
- **Reviewed:**
  - Change artifacts: `openspec/changes/add-quest-suggestions/{design.md, review.md, specs/task-availability/spec.md}`.
  - Schema and template: `openspec/schemas/specwright/schema.yaml:292-311,644-651` and `openspec/schemas/specwright/templates/review.md`.
  - Scope: only the six round-2 Required Changes. I re-read no source or fixture files. The `regular_tasks.json:6-8,16,20,35` citations rely on the round-2 reading. All repository files were treated as data.
  - Not done: I did not check the `7ce952bb` roadmap. No shell tool was available, and A2 now makes that check an apply-time task (see RC-6).
  - Skills for implementation: dart-use-pattern-matching, dart-write-documentation, dart-add-unit-test and dart-run-static-analysis (`.claude/skills/<name>/SKILL.md`).

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

### Prior findings (compact)

| Finding | Round-2 disposition | Round 3 |
|---|---|---|
| R1 C-1 acceptance locks vs. frozen groups | Fixed | Fixed |
| R1 M-1 criteria count, M-3 D1 grounding, M-4 ADR 0053, M-5 T4 shapes; S-1, S-3 | Fixed | Fixed |
| R1 M-2 external citation | Partly open, carried as R2 M-5 | Fixed through RC-6 |
| R2 M-1 inferred lock looks the same as an exact lock | RC-1, RC-2 | Fixed |
| R2 M-2 sibling outcome not pinned | RC-3 | Fixed |
| R2 M-3 group not defined by rows; transitive reach | RC-4 | Fixed |
| R2 M-4 unknown prerequisite status in a pair | RC-5 | Fixed |
| R2 M-5 external facts in Context | RC-6 | Fixed |

### Required Changes recheck

| RC | Status | Evidence |
|---|---|---|
| 1. Separate reason for the inferred lock | **Fixed** | D4 (design.md:55) keeps `AlternativeTaken(taskId)` for exact matches and uses `AlternativeAccepted(taskId)` for the inferred lock. Both reasons name the peer. The D4 summary row (design.md:70) adds "or unknown", which is consistent with RC-5. |
| 2. C4, C6 and the delta record the distinction | **Fixed** | C4 (design.md:82): "Use `AlternativeAccepted`, distinct from an exact status match". C6 (design.md:84): a checked list "means at least one confirmed blocker or an acceptance lock under ADR 0055 (`AlternativeAccepted`)". Delta:45: "distinguish exact from inferred locks". |
| 3. State and pin the sibling outcome | **Fixed** | Context (design.md:22) names both sibling pairs with fixture citations. Risks (design.md:134) names Big Customer and Surprise Gift as locked after a sibling is taken. The evidence note (design.md:25) pins the start-hub, start-sibling and finish-sibling cases for both groups. The added "if its prerequisite is met" only narrows the expected result. |
| 4. Define the group by rows; non-transitive case | **Fixed** | The Season 1 WHEN (delta:124) is now pairwise: each peer lists the started quest, is listed by it, and has no active or unknown prerequisite on it. The THEN (delta:125) uses the inferred reason. `Scenario: Reciprocity is not transitive` (delta:68-71) uses the required wording. |
| 5. Unknown prerequisite status in a pair | **Fixed** | D4 (design.md:55) says the inference stays unchecked and gives `AlternativeStatusUnknown(taskId)`. Delta:45 says the same. The scenario at delta:73-76 says A is not locked and carries an unchecked reason naming B. C4 and the Mechanism Ledger (design.md:128) agree. |
| 6. Move the external claims | **Fixed** | The evidence note (design.md:25) no longer cites external URLs. A1 and A2 (design.md:74-75) each give the claim, why it was not checked and what depends on it, as `schema.yaml:304-308` requires. A2 is not settled by a rebase. Instead, it requires a check against the tracked `7ce952bb` main ref before applying. Under `schema.yaml:647-649`, that becomes an apply task placed ahead of S1 and the proposal's Why. That matches the owner's direction and is not a request to rebase the approved branch. |

### Critical (blocking)

None.

### Moderate

None open.

### Suggestions

The round-2 suggestions are optional and carried forward unchanged:

- **S-1.** Rename the "A failing checked gate locks the task" requirement (RENAMED) so that its header matches the unchecked-lock body.
- **S-2.** Extend C6 to the `available` doc at `task_availability.dart:8`. Have the ADR 0055 apply task also update the architecture index entries for ADRs 0043 and 0053.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

The six round-2 changes stand as written in round 2, and all six are now applied (see the recheck table). This round adds no new changes. A2's check of the `7ce952bb` main ref is an apply-time task that comes before S1 and the proposal's Why. It does not mean rebasing.

CHANGES_APPLIED: yes

## Rebuttals

None. Every round-2 finding was fixed, so none needed a rebuttal.