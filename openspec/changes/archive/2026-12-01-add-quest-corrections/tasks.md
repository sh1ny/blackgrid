# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| task-catalog → Quest corrections come from recorded task screen observations | An owner observation is scoped to one mode | `test/application/catalog_controller_quest_corrections_test.dart` | mode correction does not change catalog requests | green |
| task-catalog → Quest corrections come from recorded task screen observations | Unreadable corrections leave source data available | `test/application/catalog_controller_quest_corrections_test.dart` | bad or unreadable corrections leave the upstream catalog usable | green |
| task-catalog → Quest corrections come from recorded task screen observations | An example is not a production correction | `test/data/quest_corrections_test.dart` | production asset validates without bundling the synthetic example | green |
| task-catalog → Correction keys fit the progress ledger | An authored objective uses the full slug length | `test/data/quest_corrections_test.dart` | maximum authored identity lengths fit the ledger | green |
| task-catalog → Correction keys fit the progress ledger | A correction key exceeds the slug limit | `test/data/quest_corrections_test.dart` | oversize quest, objective and retired slugs reject the file | green |
| task-catalog → Quest corrections change the quest view without changing its source snapshot | A corrected quest replaces the original once | `test/application/catalog_controller_quest_corrections_test.dart` | corrected quest replaces the visible row but not the source snapshot | green |
| task-catalog → Quest corrections change the quest view without changing its source snapshot | A missing quest appears once on cached and fresh loads | `test/application/catalog_controller_quest_corrections_test.dart` | a missing quest appears once in both cached and fresh views | green |
| task-catalog → Quest corrections change the quest view without changing its source snapshot | The upstream task catalog is not usable | `test/application/catalog_controller_quest_corrections_test.dart` | missing task catalog does not publish a partial correction-only view | green |
| task-catalog → Quest corrections change the quest view without changing its source snapshot | Advice keeps raw task state after a handoff | `test/application/quest_progress_handoff_test.dart` | quest handoff leaves the keep-sell result based on raw state | green |
| task-catalog → Quest corrections change the quest view without changing its source snapshot | Spoken quest reminders do not use joined state | `test/application/quest_progress_handoff_test.dart` | a provisional started state does not emit a spoken quest reminder | green |
| task-catalog → Matched quests take their official identity once | Source adds the previously missing quest | `test/data/quest_corrections_test.dart` | only the official quest remains when the source catches up | green |
| task-catalog → Matched quests take their official identity once | Source matches the corrected facts | `test/data/quest_corrections_test.dart` | an already corrected source row is reported without a second patch | green |
| task-catalog → Matched quests take their official identity once | Source has ambiguous matches | `test/data/quest_corrections_test.dart` | ambiguous candidates stay untouched and are reported | green |
| task-catalog → Matched quests take their official identity once | The owner resolves a same-title collision | `test/data/quest_corrections_test.dart` | pinning picks one same-title quest | green |
| task-catalog → Matched quests take their official identity once | An upgrade skips the release that first showed the match | `test/data/quest_corrections_test.dart` | retired data resolves the key without recreating the quest | green |
| task-catalog → Matched quests take their official identity once | A pinned match or a patch target is absent | `test/data/quest_corrections_test.dart` | absent pinned ids do not fall back to title matching | green |
| manual-progress → Quest state follows a confirmed official ID | An older quest state remains on the official quest | `test/application/quest_progress_handoff_test.dart` | retired identity exposes the original state after reopening | green |
| manual-progress → Quest state follows a confirmed official ID | Newer upstream evidence and clears still win | `test/application/quest_progress_handoff_test.dart` | newest occurrence, existing ties and explicit clears decide joined state | green |
| manual-progress → Quest state follows a confirmed official ID | A quest edit was already queued as the ID changed | `test/application/quest_progress_handoff_test.dart` | queued task edit uses the accepted id or obeys the scope fence | green |
| manual-progress → Quest state follows a confirmed official ID | Another mode, wipe, or objective has records | `test/application/quest_progress_handoff_test.dart` | handoff leaves other modes, inactive wipes and objective registers alone | green |
| manual-progress → Undo and Redo follow both quest identities | Undo and Redo span both quest keys | `test/application/quest_progress_handoff_test.dart` | undo and redo keep the original history across both quest keys | green |
| manual-progress → Undo and Redo follow both quest identities | A newer event under the other key replaces the shown winner | `test/application/quest_progress_handoff_test.dart` | stale shown undo cannot replace a winner from the other id | green |
| manual-progress → Undo and Redo follow both quest identities | The identity pair was withdrawn before the undo ran | `test/application/quest_progress_handoff_test.dart` | queued undo and redo conflict when their shown pair is withdrawn | green |
| local-progress → Progress values are independent typed registers | Independent objective fields | `test/domain/local_progress_test.dart` | absolute objective counts do not replace completion | green |
| local-progress → Progress values are independent typed registers | Unset and invalid counts | `test/domain/local_progress_test.dart` | unset wins without resurrection and negative counts reject | green |
| local-progress → Quest identity handoff preserves transactional undo | A scoped undo reads predecessors recorded under both keys | `test/data/local_progress_store_test.dart` | aliased task undo appends the preceding value at the official id | green |
| local-progress → Quest identity handoff preserves transactional undo | A winning official value replaced the old target | `test/data/local_progress_store_test.dart` | aliased task undo rejects a superseded provisional event | green |
| local-progress → Quest identity handoff preserves transactional undo | A quest identity pair names a different register | `test/data/local_progress_store_test.dart` | task aliases cannot compensate an objective or an unrelated task | green |

## 1. Identity contract and correction data

- [x] 1.1 Record ADR-0057 and index it in `openspec/architecture.md` (C3). Verify the only superseded portions are ADR-0041's upstream-only identity and single-register-only Undo clauses; leave the roadmap untouched.
- [x] 1.2 Write the `quest_corrections_test.dart` fixture cases from the test map; cover missing, corrected, caught-up, ambiguous and absent pinned rows, competing claims, localization fallback, file limits/provenance and boundary-size keys. Run the file red before implementing.
- [x] 1.3 Implement and document the versioned parser and pure quest-view merge, including retired bindings, no duplicate claims, diagnostics and the offline capacity warning. Bundle the empty production JSON and keep the synthetic example outside the bundle. Carry C1, C2 and C6; run the fixture file green and verify both production arrays are empty for this change.

## 2. Catalog publication and reporting

- [x] 2.1 Write the `catalog_controller_quest_corrections_test.dart` cases from the test map and a Settings fixture that finds the caught-up diagnostic. Include a late cached completion versus a newer accepted refresh. Run the new cases red.
- [x] 2.2 Wire the one-time bundled file read and effective view into both accepted catalog paths; keep cache contents, requests and freshness unchanged. Show diagnostics under Item and map data. Run the new cases green and rerun the existing catalog-controller, cached-store and Settings catalog cases.

## 3. Guarded ledger Undo

- [x] 3.1 Add the three scoped alias Undo cases from the test map to `local_progress_store_test.dart`; verify they fail before implementation.
- [x] 3.2 Extend guarded Undo to check both heads and find the strict predecessor inside its current transaction, then write once to the official register with the original event link. Cover ordinary Undo, exact request retry, scope and raw history preservation by rerunning the ledger test file and the two green domain cases.

## 4. Quest state handoff

- [x] 4.1 Add `quest_progress_handoff_test.dart` cases from the test map with the real local ledger and deterministic queue fences. Run them red before wiring handoff.
- [x] 4.2 Join only quest task-state projection, route new manual state to the accepted canonical target, and pass the shown/current pair through Undo and Redo (C4, C5, C7). Verify the handoff fixtures, manual progress, quest tree and local progress access callers, including raw advice and reminders while the quest views see joined state.

## Workflow follow-up

- Verify the change offline and run the independent pre-ship review. Ship and watch CI, Codex and KintsugiReview, then archive on the PR branch and wait for CI on the archive head. The owner merges.
- Verify no live-game behavior here. The owner adds real observations after merge; the milestone's separate live-game check remains with the owner.
