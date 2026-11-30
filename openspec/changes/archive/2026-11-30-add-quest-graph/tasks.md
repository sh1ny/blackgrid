# Quest graph tasks

## Test map

Test paths are relative to `packages/blackgrid_progress/`.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| R1 · Task item rewards retain phase and quantity | Start and finish items from the existing dataset | `test/quest_item_rewards_test.dart` | parses ordered reward phases through shared objective rebuild | green |
| R2 · Task item rewards retain phase and quantity | Bad reward data stays local to its phase or quantity | `test/quest_item_rewards_test.dart` | keeps malformed rewards local to their phase or quantity | green |
| R3 · Task item rewards retain phase and quantity | Empty item list is known | `test/quest_item_rewards_test.dart` | distinguishes an empty reward phase from an absent phase | green |
| R4 · Stored catalogs retain item rewards compatibly | Item grants survive a round trip | `test/quest_item_rewards_test.dart` | restores known and unknown quantities through shared objective rebuild | green |
| R5 · Stored catalogs retain item rewards compatibly | Older catalog remains usable | `test/quest_item_rewards_test.dart` | restores older tasks with rewards unknown and other facts intact | green |
| R6 · Stored catalogs retain item rewards compatibly | Malformed stored reward field | `test/quest_item_rewards_test.dart` | rejects wrong-typed stored reward lists | green |
| G1 · Trader views preserve prerequisite edges | Every edge in every frozen mode | `test/quest_graph_test.dart` | trader views preserve every source quest and prerequisite row | green |
| G2 · Trader views preserve prerequisite edges | Cross-trader prerequisite | `test/quest_graph_test.dart` | keeps a cross-trader prerequisite in the dependent trader view | green |
| G3 · Trader views preserve prerequisite edges | No quests for a trader | `test/quest_graph_test.dart` | returns an empty view for a trader without quests | green |
| G4 · Trader views preserve prerequisite edges | Quest has no assigned trader | `test/quest_graph_test.dart` | keeps quests without a trader in the unassigned view | green |
| G5 · Unlock paths list the full known chain | Full chain for every frozen target | `test/quest_graph_test.dart` | every frozen unlock path is complete and prerequisite first | green |
| G6 · Unlock paths list the full known chain | Unknown requirements in the chain | `test/quest_graph_test.dart` | deduplicates a shared ancestor and reports its unknown prerequisites | green |
| G7 · Unlock paths list the full known chain | Target requirements are unknown | `test/quest_graph_test.dart` | reports unknown prerequisites on the target itself | green |
| G8 · Unlock paths list the full known chain | No prerequisites and unknown quest are distinct | `test/quest_graph_test.dart` | distinguishes a root path from an unknown target | green |
| G9 · Direct unlock lookup retains statuses | Direct dependents across traders | `test/quest_graph_test.dart` | returns only direct unlocks with their accepted statuses | green |
| G10 · Direct unlock lookup retains statuses | No dependents | `test/quest_graph_test.dart` | returns no direct unlocks for a leaf or unknown task | green |
| G11 · Invalid graphs fail only in planning | Every frozen mode is acyclic | `test/quest_graph_test.dart` | all frozen source graphs are acyclic | green |
| G12 · Invalid graphs fail only in planning | Cycle does not discard other catalog facts | `test/quest_rewards_and_flags_test.dart` | a graph cycle leaves reward and flag queries usable | green |
| G13 · Invalid graphs fail only in planning | Invalid graph identities | `test/quest_graph_test.dart` | rejects duplicate and dangling quest IDs | green |
| G14 · Item lookup finds all rewarding quests | Every item lookup matches the frozen source | `test/quest_rewards_and_flags_test.dart` | finds every rewarding quest for every source item by mode | green |
| G15 · Item lookup finds all rewarding quests | Unknown phase or repeated item | `test/quest_rewards_and_flags_test.dart` | indexes usable phases and returns each rewarding quest once | green |
| G16 · Unknown goal flags count as unchecked | Frozen counts match both flags | `test/quest_rewards_and_flags_test.dart` | both flag totals match the frozen source in each mode | green |
| G17 · Unknown goal flags count as unchecked | Unchecked is not false | `test/quest_rewards_and_flags_test.dart` | counts true false and unknown independently for each goal | green |
| G18 · Frozen quest proofs cover every supported mode | Complete source projection | `test/quest_graph_fixture_test.dart` | all supported projections match their source manifest | green |
| G19 · Frozen quest proofs cover every supported mode | Fixture changed without a new capture | `test/quest_graph_fixture_test.dart` | rejects a changed projection against its recorded digest | green |

## 1. Record the quest planning contract

- [x] 1.1 Record accepted ADR-0053 and index it in `openspec/architecture.md`. Carry C3, C4 and C9: graph failure is local, reward fields are additive to format 1, and item reward IDs are not resolved against item stock. Verify the ADR and index agree on the scope and the two ADRs it extends.
- [x] 1.2 Record the owner's Claude CLI review route in `openspec/specwright.yaml`; confirm the pinned selector returns `claude` under OMP and does not select Codex.

## 2. Retain start and finish item rewards

- [x] 2.1 Write the six tests R1–R6 in `test/quest_item_rewards_test.dart`. Exercise both wire and stored paths through a shared objective ID, an unknown quantity on a usable ID, all malformed/absent phase variants, and old format 1 JSON. Run the file and record the missing behavior.
- [x] 2.2 Add ordered nullable reward lists, wire parsing, the shared-objective copy and format 1 round trip in the progress package. Keep existing refresh validation and storage behavior. Verify R1–R6 pass and carry C8 to the task-catalog delta. Run the existing catalog model and parser tests that consume the result.

## 3. Freeze all three source modes

- [x] 3.1 Write G18–G19 in `test/quest_graph_fixture_test.dart` before creating the fixtures. Run the file and record the missing proof. Use a package test helper to read and verify the files, including a digest mismatch supplied in memory.
- [x] 3.2 Capture the compact regular, PvE and seasonal projections, their provenance and hashes in `test/fixtures/quest_graph/`. Keep the old excerpts untouched. Verify G18–G19 pass and carry C7 to the quest-planning delta.

## 4. Build and query prerequisites

- [x] 4.1 Write G1–G11 and G13 in `test/quest_graph_test.dart`. Compare trader edge rows and statuses to the frozen wire. Independently check acyclicity and the exact ancestor set and ordering for every target. Add small cases for cross-trader references, unknowns and invalid identities. Run the file and record the missing behavior.
- [x] 4.2 Implement the read-only graph, trader views, unlock paths and direct unlock lookup. Verify G1–G11 and G13 pass; carry C1, C2 and C10 to the quest-planning delta. Test a cycle here as well as the independent query behavior in 5.1.

## 5. Index rewards and count flags

- [x] 5.1 Write G12 and G14–G17 in `test/quest_rewards_and_flags_test.dart`. Compare every rewarding quest and both flag totals to the frozen wire. Use synthetic catalogs to cover repeats, an unknown phase, mixed flag states and an invalid graph. Run the file and record the missing behavior.
- [x] 5.2 Implement the independent item index and flag counts. Verify G12 and G14–G17 pass; carry C5 and C6 to the quest-planning delta. Run the portable package audit with the scoped tests.

## Workflow follow-up

- Use the owner-approved apply gate before writing Dart or committing. Run the gaming check before full local analysis, suites or builds; if the owner is gaming, require the hosted PR checks for the same commit.
- Run the Claude pre-ship review, open the PR, and archive on the PR branch before merge. Verify the required reviewer and hosted checks before the authorized Specwright agent merge.
