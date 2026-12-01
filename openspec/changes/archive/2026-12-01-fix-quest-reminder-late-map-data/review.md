# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 (fresh-context subagent, Claude Code, claude-opus-5-5) gave APPROVE_WITH_CHANGES with three Moderate findings (M1 citations, M2 notification invariant and ADR-0002, M3 dropped tested behavior), one suggestion (S1) and five Required Changes.
- **Reviewer:** Claude Code session (claude-opus-5-5). This round rechecks only round one's Required Changes.
- **Reviewed:**
  - **Change artifacts:** the updated `openspec/changes/fix-quest-reminder-late-map-data/design.md`, checked against round one's Required Changes 1-5. The author reports no changes to the proposal or spec, so they were not reread.
  - **Round one reviewed:** `proposal.md`, `design.md` and `specs/audio-alerts/spec.md`, checked against `openspec/specs/audio-alerts/spec.md:107-128`. It also read ADR-0047 and ADR-0002, the source files `lib/application/alerts_controller.dart`, `lib/application/app_services.dart:80-180,505-539`, `lib/application/map_controller.dart:1-340,560-680,1003-1017`, `lib/maps/quest_objective_refs.dart`, `lib/domain/map_marker_query.dart` and `lib/domain/alert_rules.dart:30-120`, and the tests `test/maps/quest_objective_refs_test.dart` and `test/application/map_controller_test.dart:35-67`.
  - **Source and tests reread this round:** `test/maps/quest_objective_refs_test.dart` (whole file), to confirm that the narrowed range `:18-42` in the new Flow line covers every test case, and `lib/domain/map_marker_query.dart:1-70`, to confirm that C2's category wording excludes the broader `isQuest` (`:52-55`).
  - **Not checked:** The author reports verifying the cited source, ADR and test paths with `git ls-files --error-unmatch`. I had no shell this round and did not rerun that check.

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

### Critical (blocking)

None.

### Moderate

**M1: Two citations do not show what they claim.**

- **Context citation is on the wrong lines.** Context says "Source changes already clear the waiting note without playing the quest reminder (`lib/application/alerts_controller.dart:435-443`)". Those lines are `_guardRule`'s body and `_onLifecycleBatch`. The clear-if-resolved logic D2 says it will share is `_onSourceChanged` at `alerts_controller.dart:444-452`, in particular line 448-450. D2 depends on this claim. The claim is true, but the citation does not show it.
- **Triage T2 citation stops one line short.** T2 cites "The existing waiting flag and map ID (`lib/application/alerts_controller.dart:144-146`)". Line 146 is `_questWaiting`, but the map ID `_questMapId` is on line 147, outside the range.

**Round 2: Resolved.** Context now cites `alerts_controller.dart:444-452` (`design.md:21`). T2 now cites `:144-147` (`design.md:8`). Both match Required Change 1 exactly.

**M2: The notification invariant the fix depends on has no carried constraint, and the in-force ADR that makes it fragile is not listed.**

- **The fix relies on an incidental notification.** When a pack loads, `initialize()` notifies only through `_requestScene()`. That happens on the no-viewport early return (`map_controller.dart:609-613`) or before the scene load (`:627`), not through an explicit "inventory changed" notification (`:170-175`).
- **ADR-0002 invites exactly the change that would break it.** ADR-0002 is in force (`docs/adr/0002-sdk-notifiers-and-composition-root.md:27`). It records that `MapController` notifies on every change and says narrowing that "is a change inside this decision". A future change that skips the notification when no scene work is needed would silently bring back #123. Nothing in `## Carried constraints` says that pack installs, `publishMarkers` and reinitialization must notify `QuestMapSource` listeners.
- **D2's rejected alternative is not carried either.** D2 rejects adding Map to Alerts' general listener list, `_sources` at `alerts_controller.dart:171`. If that happened, every pan or zoom notification would run `_plan()`: it would recompute deadlines and cancel and re-arm the deadline timer (`:492-522`). Resource Bounds states "it never replans timers", but no destination preserves that.
- **The ADRs section names only ADR-0047.** It should also name ADR-0002, which directly constrains D2.

**Round 2: Resolved.**

- **C3** (`design.md:58`) lists the same four triggers: pack install, live marker publication, reinitialization and load failure. It requires them to notify `QuestMapSource` listeners regardless of scene or viewport state, and its kind and destination are unchanged. The wording names the four triggers instead of "every change to the inventory", but the list is the same as the required text's, so the constraint means the same thing.
- **C4** (`design.md:59`) carries the rejected alternative. "Run timer planning" stands in for `_plan()`. The destination now names the method, `_onQuestMapChanged`, which is more specific than the required "Map listener method".
- **ADR-0002** is listed under "In force, constraining this change" (`design.md:134`), with the required reasoning: D2 keeps pan and zoom notifications out of timer planning, and C3 keeps inventory changes notifying if Map later narrows its notifications.

**M3: Deleting the parser and `markersFor` drops tested behavior that C2 does not carry.**

D1 deletes `questObjectiveRefs` and `markersFor`. Their tests pin four behaviors:

- Only `questObjectives` markers count, and markers missing either ID are skipped (`test/maps/quest_objective_refs_test.dart:30-42`).
- Live markers take precedence over bundled ones.
- A map that a live publication omits gives an empty list, not `null`.
- A missing pack or map gives `null` (`test/application/map_controller_test.dart:35-67`).

C2 carries only null-versus-empty and "the given map, not the viewed map". This matters because `MapMarkerMetadata.isQuest` is broader than the old category filter (`map_marker_query.dart:52-55`). An implementer reading "obtains IDs from `MapMarkerMetadata`" could filter on `isQuest` and admit other marker types, and nothing would flag it. The design also never says these tests move to the new query, so the build could delete them along with the APIs.

**Round 2: Resolved.**

- **C2** (`design.md:57`) now covers all four behaviors:
  - Only `questObjectives` markers with both IDs count.
  - Published live markers take precedence.
  - A map omitted from a publication is empty.
  - An unavailable map gives `null`.
- **Category, not `isQuest`.** `questObjectives` is in code format and lowercase, which is the category value the old parser matched (`quest_objective_refs_test.dart:21,36`). The third diagram labels the edge "questObjectives category". `isQuest` matches the type `QuestObjectives` (capitalized) and any category containing "quest" (`map_marker_query.dart:52-55`), so it cannot be mistaken for this wording.
- **"Both IDs"** means the task ID and the objective ID. The third diagram names them as `sourceId` and `questTaskId`.
- **The Flow & State Gaps line** (`design.md:119`) moves the cases to the new query's tests before the old interfaces are removed. It cites `quest_objective_refs_test.dart:18-42` instead of the whole file. That range is the entire `main()` and holds both test cases, so no case is left out.

### Suggestions

**S1: Add a spec scenario for late map data while progress is still missing.**

When map data arrives but active-mode progress is still unavailable, the waiting note should remain and nothing should play. The design's Flow describes this case, but the spec does not pin it. A test for it is cheap and guards against clearing the note on map data alone.

*Round 2: Not taken up. The spec is unchanged, as the author reports. This is a suggestion and does not block.*

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **Fix the two citations (M1).**
   - In `design.md` `## Context`, change `lib/application/alerts_controller.dart:435-443` to `lib/application/alerts_controller.dart:444-452`.
   - In the Triage T2 row, change `lib/application/alerts_controller.dart:144-146` to `lib/application/alerts_controller.dart:144-147`.
2. **Carry the notification invariant (M2).** Add to `## Carried constraints`:
   `- **C3:** Every change to which inventory `questObjectivesFor` would read (pack install, `publishMarkers`, reinitialization, load failure) notifies `QuestMapSource` listeners, independent of scene or viewport state. Kind: invariant. Destination: doc comment: lib/application/map_controller.dart QuestMapSource.`
3. **Carry D2's rejected alternative (M2).** Add to `## Carried constraints`:
   `- **C4:** Map notifications reach Alerts only through the quest-note recheck; they never join the general source listeners or call `_plan()`. Kind: rejected alternative. Destination: doc comment: lib/application/alerts_controller.dart AlertsController's Map listener method.`
4. **List ADR-0002 (M2).** In `## ADRs`, under "In force, constraining this change", add: `ADR-0002: controllers are ChangeNotifiers composed in AppServices, and MapController notifies on every pan or zoom. D2 keeps those notifications out of timer planning, and C3 keeps inventory changes notifying if that consequence is later narrowed.`
5. **Extend C2 and keep the tests (M3).**
   - Append to C2: `Only markers of category `questObjectives` with both a task ID and an objective ID count; a published live inventory takes precedence over bundled markers, and a map omitted from a publication is empty.`
   - Add to `## Flow & State Gaps`: `The cases in test/application/map_controller_test.dart:35-67 and test/maps/quest_objective_refs_test.dart move to the new query's tests before the old APIs are deleted.`

**Round 2 recheck:** All five edits are present in `design.md` and are satisfactory:

1. Lines 8 and 21.
2. C3 at line 58.
3. C4 at line 59.
4. ADR-0002 at line 134.
5. C2 at line 57 and the Flow line at line 119.

The author reworded edits 2-5. Each reworded edit keeps the required meaning and the same or a more specific destination, as noted under M2 and M3.

<!-- yes (applied, and re-checked by the reviewer - only the reviewer sets it) | no (outstanding) | n/a (any other verdict) -->
CHANGES_APPLIED: yes

## Rebuttals

<!-- Author: fixed (cite) or rebutted (reason) per finding. A Critical/Moderate rebuttal counts only once marked "accepted by reviewer". -->