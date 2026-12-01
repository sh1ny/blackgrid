# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 gave APPROVE_WITH_CHANGES with four Required Changes: M1 (lock-visibility claims), M2 (Progress's unavailable reason tied to graph state), M3 (Tree navigation from Progress undefined) and M4 (loose goal-count scenario). It also made three suggestions (S-a ADR number, S-b stored keys, S-c scenario split).
- **Reviewer:** cross-model CLI (claude, Claude Opus 5.5)
- **Reviewed:** openspec/changes/add-progress-goals/{review.md (round 1), proposal.md, design.md, specs/quest-tree/spec.md, specs/quest-planning/spec.md}; openspec/specs/quest-tree/spec.md (the "Inspector shows the selected quest" base block); openspec/schemas/specwright/schema.yaml (review artifact); openspec/schemas/specwright/templates/review.md; lib/ (search for `evaluateTasks`, `.suggest(`, `PlayerProgress`, `LoyaltyUnset`, `QuestSuggestion`, `traderLoyalty`); lib/ui/quests/quest_inspector.dart:48-98 and its `openQuest` lines; lib/ui/quests/quests_screen.dart:59-64,325-424; lib/application/quest_tree_controller.dart:378-384; packages/targrid_progress/lib/src/quest_graph.dart:134-158. Only the four Required Changes and the sources they cite were rechecked. Applicable skills: dart-use-pattern-matching, dart-write-documentation, dart-add-unit-test, dart-run-static-analysis, flutter-add-widget-test (.claude/skills/<name>/SKILL.md); none bears on a design recheck.

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

### Critical (blocking)

None.

### Moderate

None open. Recheck of round 1's Required Changes:

**RC1 (M1): applied.**
- D1 Important (design.md:33): applied word for word.
- Mechanism Ledger row (design.md:166): applied word for word.
- proposal.md:12 and proposal.md:13: applied word for word.
- S4 Important (proposal.md:69): applied word for word.
- Release Notes, Fixed: the "no longer assumes level 1" sentence is removed. Only the Fence Settings item remains (proposal.md:81-83).
- Context: the author used different wording, as a separate bullet (design.md:21). It still says the change is "a portable-contract change with no in-app lock display in this milestone". It cites `QuestGraph.suggest` (quest_graph.dart:138-158) and the tree and inspector showing recorded states only (quest_tree_controller.dart:378-384; quest_inspector.dart:48-98). All three ranges support what they are cited for. The design's text leaves out the round-1 statement that nothing under `lib/` calls `evaluateTasks` or builds `PlayerProgress`. I searched `lib/` again and found no match for `evaluateTasks`, `.suggest(`, `PlayerProgress`, `LoyaltyUnset`, `QuestSuggestion` or `traderLoyalty`, so the conclusion still holds on this base. The finding is resolved.

**RC2 (M2): applied.**
- D3 now has a "Data states" bullet (design.md:47). It takes the no-mode, loading and no-catalog states from `ManualProgressController.progressCatalog` and the catalog status, never from `areaState`. It shows `progressUnavailableReason` in Progress whatever the graph state. Its note that the banner appears only for `QuestReady` matches quests_screen.dart:368-375.
- The Failure & Visibility "Progress read" row reads "with the unavailable reason shown in Progress regardless of graph state" (design.md:141).
- The scenario "Graph error and unreadable progress" is present with the required WHEN and THEN (specs/quest-tree/spec.md:49-51).

**RC3 (M3): applied.** The owner chose this: "Both jump back to Tree (search, or that quest)."
- D3 (design.md:46): the trader chips, search field and reward filter are hidden while Progress is shown. Ctrl F and the inspector's quest-opening actions return to Tree before they act. The four `openQuest` citations (quest_inspector.dart:59,169,198,226) match the code. D3 leaves the inspector's layout and contents unchanged.
- D3 Rejected (design.md:48): includes "Apply inspector navigation to the hidden tree, which looks like a no-op to the player."
- Flow & State Gaps, third bullet (design.md:158): states the same rule.
- D3 Chosen by (design.md:51) records the owner's words, and summary row D3 (design.md:63) was updated with it. No `Chosen by: user` decision was reversed.
- Spec: the round-1 change asked for one scenario combining both triggers under "Quests has a read-only Progress view". The author instead added the requirement "Quest navigation from Progress returns to Tree" (specs/quest-tree/spec.md:53-69). It has single-trigger scenarios for the inspector link and for Ctrl F, plus one for an ordinary switch that keeps Tree hidden and unfocusable. Together they assert everything the requested scenario asserted. The inspector scenario covers every quest-opening action, not only another trader's quest, and the split also follows S-c. I accept this as applying RC3.
- Inspector delta check: the MODIFIED "Inspector shows the selected quest" block changes only its last sentence. The base text "The area SHALL NOT show … goal counts or trader loyalty" becomes "Goal counts and trader loyalty SHALL appear in the Progress pane, not in the inspector or the Tree pane". The inspector's contents and scenarios match the base spec (openspec/specs/quest-tree/spec.md:292-311).

**RC4 (M4): applied word for word** (specs/quest-planning/spec.md:13-16).
- Kappa: A (unknown) is unchecked, B is false, and C (true, failed) counts as required but not finished, so 0 of 1 with 1 unchecked.
- Lightkeeper: A (true, finished) gives 1 finished, B is false, and C (unknown) is unchecked, so 1 of 1 with 1 unchecked.

### Suggestions

- **S-a:** ADR-0057 is kept on purpose; it is reserved for this change while a parallel change works from the same base. No action is needed. The ADR-writing task should still confirm that 0057 is free when it writes the file.
- **S-b:** addressed. D1's "Stored row validation" (design.md:30) treats a non-integer, noncanonical or unlisted key as a damaged stored progress block that leaves item data alone.
- **S-c:** addressed. "Missing catalog" and "Unreadable progress with catalog data" are now separate scenarios with one trigger each (specs/quest-tree/spec.md:37-43).

Rebase note: quest corrections reached `main` as ADR-0057. The trader loyalty decision moved to ADR-0058; its scope did not change.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

Round 1's four Required Changes (M1–M4) are applied as rechecked above. RC1's Context text and RC3's spec layout differ from the requested wording, but each makes the same statements and they are accepted. No new Required Changes.

<!-- yes (applied, and re-checked by the reviewer - only the reviewer sets it) | no (outstanding) | n/a (any other verdict) -->
CHANGES_APPLIED: yes

## Rebuttals

- M1: fixed (design.md:21,33,166; proposal.md:12-13,69,81-83). Accepted by reviewer.
- M2: fixed (design.md:47,141; specs/quest-tree/spec.md:49-51). Accepted by reviewer.
- M3: fixed (design.md:46,48,51,63,158; specs/quest-tree/spec.md:53-69). Accepted by reviewer.
- M4: fixed (specs/quest-planning/spec.md:13-16). Accepted by reviewer.