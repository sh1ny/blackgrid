# Tasks

The design was approved by the owner (item 195: "Approve, build it with OMP") after design review round 8 returned `VERDICT: APPROVE`. Every Dart task follows the "Dart and Flutter code" section of `AGENTS.md`. Load these skills first: `dart-use-pattern-matching`, `dart-write-documentation` and `dart-add-unit-test`, plus `flutter-add-widget-test` for widget tests and `dart-run-static-analysis` before each group is ticked. Tests never sleep and never assert on timing. A held store or read uses a `Completer`, and clocks are injected. The design's `## Test map` section says which layer proves each invariant. Follow it.

Every group ends green on `mise run analyze` and `mise run test`, and its files are formatted with `dart format`.

## Test map

Test names follow the repository's `<capability>: <scenario>` convention. Rows marked `green` already pass and ride along unchanged in a MODIFIED requirement.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| manual-progress → A fenced entry writes only to the wipe it was shown for | Wipe changed before a fenced entry | `test/application/manual_progress_controller_test.dart` | manual-progress: Wipe changed before a fenced entry | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Wipe changed while the entry was queued | `test/application/manual_progress_controller_test.dart` | manual-progress: Wipe changed while the entry was queued | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Mode changed while the entry was queued | `test/application/manual_progress_controller_test.dart` | manual-progress: Mode changed while the entry was queued | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Fenced undo of a replaced record | `test/application/manual_progress_controller_test.dart` | manual-progress: Fenced undo of a replaced record | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | First fenced entry with no wipe | `test/application/manual_progress_controller_test.dart` | manual-progress: First fenced entry with no wipe | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Wipe created but the entry failed | `test/application/manual_progress_controller_test.dart` | manual-progress: Wipe created but the entry failed | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Fenced first entry whose wipe creation fails | `test/application/manual_progress_controller_test.dart` | manual-progress: Fenced first entry whose wipe creation fails | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Entry finished after a mode round trip | `test/application/manual_progress_controller_test.dart` | manual-progress: Entry finished after a mode round trip | red |
| manual-progress → A fenced entry writes only to the wipe it was shown for | Entry without a fence | `test/application/manual_progress_controller_test.dart` | manual-progress: Entry without a fence | red |
| quest-tree → Quests area shows one trader's quests | Default trader on first show | `test/application/quest_tree_controller_test.dart` | quest-tree: Default trader on first show | red |
| quest-tree → Quests area shows one trader's quests | Switching trader keeps the area | `test/ui/quests/quests_screen_test.dart` | quest-tree: Switching trader keeps the area | red |
| quest-tree → Every quest is under one trader chip | Quest with no trader | `test/application/quest_tree_controller_test.dart` | quest-tree: Quest with no trader | red |
| quest-tree → Every quest is under one trader chip | Link between two groups under Other | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Link between two groups under Other | red |
| quest-tree → Every quest is under one trader chip | Search reaches an Other quest | `test/application/quest_tree_controller_test.dart` | quest-tree: Search reaches an Other quest | red |
| quest-tree → Quests view state is kept per mode | Current trader missing after a mode change | `test/application/quest_tree_controller_test.dart` | quest-tree: Current trader missing after a mode change | red |
| quest-tree → Quests view state is kept per mode | Mode round trip | `test/application/quest_tree_controller_test.dart` | quest-tree: Mode round trip | red |
| quest-tree → Trader graph separates chains from standalone quests | Prerequisite order in a chain | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Prerequisite order in a chain | red |
| quest-tree → Trader graph separates chains from standalone quests | Standalone quests | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Standalone quests | red |
| quest-tree → Trader graph separates chains from standalone quests | Trader with no chains | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Trader with no chains | red |
| quest-tree → Trader graph separates chains from standalone quests | Only an external prerequisite | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Only an external prerequisite | red |
| quest-tree → Oversized chains fall back to a grid | Sparse long chain | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Sparse long chain | red |
| quest-tree → Oversized chains fall back to a grid | Dense two-column view | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Dense two-column view | red |
| quest-tree → Nodes and edges never overlap | Every trader at both widths | `test/ui/quests/quest_tree_geometry_test.dart` | quest-tree: Every trader at both widths | red |
| quest-tree → Nodes and edges never overlap | Edge spanning several columns | `test/ui/quests/quest_tree_layout_test.dart` | quest-tree: Edge spanning several columns | red |
| quest-tree → Nodes and edges never overlap | Long quest name | `test/ui/quests/quest_tree_geometry_test.dart` | quest-tree: Long quest name | red |
| quest-tree → Prerequisites from other traders appear in place | Cross-trader prerequisite | `test/ui/quests/quests_screen_test.dart` | quest-tree: Cross-trader prerequisite | red |
| quest-tree → Prerequisites from other traders appear in place | Opening the owning trader | `test/ui/quests/quests_screen_test.dart` | quest-tree: Opening the owning trader | red |
| quest-tree → Prerequisites from other traders appear in place | Owning trader not in the catalog | `test/ui/quests/quests_screen_test.dart` | quest-tree: Owning trader not in the catalog | red |
| quest-tree → Selecting a quest traces its unlock path | Path highlight | `test/ui/quests/quests_screen_test.dart` | quest-tree: Path highlight | red |
| quest-tree → Selecting a quest traces its unlock path | Path through another trader | `test/application/quest_tree_controller_test.dart` | quest-tree: Path through another trader | red |
| quest-tree → Selecting a quest traces its unlock path | Unknown prerequisites on the path | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Unknown prerequisites on the path | red |
| quest-tree → Selecting a quest traces its unlock path | Clearing the selection | `test/ui/quests/quests_screen_test.dart` | quest-tree: Clearing the selection | red |
| quest-tree → Selecting a quest traces its unlock path | Selected quest leaves the data | `test/application/quest_tree_controller_test.dart` | quest-tree: Selected quest leaves the data | red |
| quest-tree → Nodes show the recorded quest state | States from the store | `test/ui/quests/quests_screen_test.dart` | quest-tree: States from the store | red |
| quest-tree → Nodes show the recorded quest state | Cleared state | `test/ui/quests/quests_screen_test.dart` | quest-tree: Cleared state | red |
| quest-tree → Search finds quests and reward items | Quest result in another trader | `test/application/quest_tree_controller_test.dart` | quest-tree: Quest result in another trader | red |
| quest-tree → Search finds quests and reward items | Item result | `test/application/quest_tree_controller_test.dart` | quest-tree: Item result | red |
| quest-tree → Search finds quests and reward items | No match | `test/application/quest_tree_controller_test.dart` | quest-tree: No match | red |
| quest-tree → Search finds quests and reward items | Item that no quest rewards | `test/application/quest_tree_controller_test.dart` | quest-tree: Item that no quest rewards | red |
| quest-tree → Search results work by keyboard | Picking by keyboard at 960 pixels | `test/ui/shell_quests_test.dart` | quest-tree: Picking by keyboard at 960 pixels | red |
| quest-tree → Reward filter marks the quests that reward an item | Filter across traders | `test/application/quest_tree_controller_test.dart` | quest-tree: Filter across traders | red |
| quest-tree → Reward filter marks the quests that reward an item | Quantity unknown | `test/application/quest_tree_controller_test.dart` | quest-tree: Quantity unknown | red |
| quest-tree → Reward filter marks the quests that reward an item | Selection and filter together | `test/ui/quests/quests_screen_test.dart` | quest-tree: Selection and filter together | red |
| quest-tree → Reward filter marks the quests that reward an item | Trader with no match | `test/ui/quests/quests_screen_test.dart` | quest-tree: Trader with no match | red |
| quest-tree → Reward filter marks the quests that reward an item | Unknown reward phase | `test/application/quest_tree_controller_test.dart` | quest-tree: Unknown reward phase | red |
| quest-tree → Reward filter marks the quests that reward an item | Clearing the filter | `test/application/quest_tree_controller_test.dart` | quest-tree: Clearing the filter | red |
| quest-tree → The quest menu sets a quest's state by hand | Marking a quest finished | `test/ui/quests/quest_menu_test.dart` | quest-tree: Marking a quest finished | red |
| quest-tree → The quest menu sets a quest's state by hand | Clear and undo | `test/ui/quests/quest_menu_test.dart` | quest-tree: Clear and undo | red |
| quest-tree → The quest menu sets a quest's state by hand | Mark or Clear fails | `test/ui/quests/quest_menu_test.dart` | quest-tree: Mark or Clear fails | red |
| quest-tree → The quest menu sets a quest's state by hand | Undo conflict | `test/ui/quests/quest_menu_test.dart` | quest-tree: Undo conflict | red |
| quest-tree → The quest menu sets a quest's state by hand | Undo storage failure | `test/ui/quests/quest_menu_test.dart` | quest-tree: Undo storage failure | red |
| quest-tree → The quest menu sets a quest's state by hand | First save creates the wipe, then fails | `test/ui/quests/quest_menu_test.dart` | quest-tree: First save creates the wipe, then fails | red |
| quest-tree → The quest menu sets a quest's state by hand | Scope changes while the menu is open | `test/ui/quests/quest_menu_test.dart` | quest-tree: Scope changes while the menu is open | red |
| quest-tree → The quest menu sets a quest's state by hand | Stale pick after a mode change | `test/ui/quests/quest_menu_test.dart` | quest-tree: Stale pick after a mode change | red |
| quest-tree → The quest menu sets a quest's state by hand | Undo acts on the change the player saw | `test/ui/quests/quest_menu_test.dart` | quest-tree: Undo acts on the change the player saw | red |
| quest-tree → The quest menu sets a quest's state by hand | Stale pick after a wipe change | `test/ui/quests/quest_menu_test.dart` | quest-tree: Stale pick after a wipe change | red |
| quest-tree → The quest menu sets a quest's state by hand | Entries disabled | `test/ui/quests/quest_menu_test.dart` | quest-tree: Entries disabled | red |
| quest-tree → The quest menu sets a quest's state by hand | Escape returns focus | `test/ui/quests/quest_menu_test.dart` | quest-tree: Escape returns focus | red |
| quest-tree → Manual states persist and the newest change wins | Survives a restart | `test/application/quest_state_persistence_test.dart` | quest-tree: Survives a restart | red |
| quest-tree → Manual states persist and the newest change wins | Newer log record wins | `test/application/quest_state_persistence_test.dart` | quest-tree: Newer log record wins | red |
| quest-tree → Manual states persist and the newest change wins | Older log record loses | `test/application/quest_state_persistence_test.dart` | quest-tree: Older log record loses | red |
| quest-tree → Inspector shows the selected quest | Full details | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Full details | red |
| quest-tree → Inspector shows the selected quest | Unknown flags and rewards | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Unknown flags and rewards | red |
| quest-tree → Inspector shows the selected quest | Reward item missing from item data | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Reward item missing from item data | red |
| quest-tree → Inspector shows the selected quest | Prerequisite needing a status other than finished | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Prerequisite needing a status other than finished | red |
| quest-tree → Unlock path rows show the status each quest needs | Path needs different statuses | `test/ui/quests/quest_inspector_test.dart` | quest-tree: Path needs different statuses | red |
| quest-tree → Area states explain missing data | No quest data | `test/application/quest_tree_controller_test.dart` | quest-tree: No quest data | red |
| quest-tree → Area states explain missing data | Unknown mode | `test/application/quest_tree_controller_test.dart` | quest-tree: Unknown mode | red |
| quest-tree → Area states explain missing data | Loading | `test/application/quest_tree_controller_test.dart` | quest-tree: Loading | red |
| quest-tree → Area states explain missing data | Catalog with no quests | `test/application/quest_tree_controller_test.dart` | quest-tree: Catalog with no quests | red |
| quest-tree → Area states explain missing data | Refresh in the same mode | `test/ui/quests/quests_screen_test.dart` | quest-tree: Refresh in the same mode | red |
| quest-tree → An invalid graph is an error only in Quests | Cycle in the data | `test/ui/quests/quests_screen_test.dart` | quest-tree: Cycle in the data | red |
| quest-tree → An invalid graph is an error only in Quests | Data fixed by a refresh | `test/ui/quests/quests_screen_test.dart` | quest-tree: Data fixed by a refresh | red |
| quest-tree → Unreadable progress keeps the graph | Progress file locked | `test/ui/quests/quests_screen_test.dart` | quest-tree: Progress file locked | red |
| quest-tree → Unreadable progress keeps the graph | Read fails after a known state | `test/ui/quests/quests_screen_test.dart` | quest-tree: Read fails after a known state | red |
| quest-tree → Keyboard reaches every quest and action | Moving along a chain | `test/ui/quests/quest_keyboard_test.dart` | quest-tree: Moving along a chain | red |
| quest-tree → Keyboard reaches every quest and action | Every quest reachable | `test/ui/quests/quest_keyboard_test.dart` | quest-tree: Every quest reachable | red |
| quest-tree → Keyboard reaches every quest and action | No neighbour | `test/ui/quests/quest_keyboard_test.dart` | quest-tree: No neighbour | red |
| quest-tree → Quest menu and labels work without a pointer | Picking by keyboard | `test/ui/quests/quest_menu_test.dart` | quest-tree: Picking by keyboard | red |
| quest-tree → Quest menu and labels work without a pointer | Screen reader label | `test/ui/quests/quests_screen_test.dart` | quest-tree: Screen reader label | red |
| workspace-shell → Selection semantics survive the new layout | Selection changes across areas | `test/ui/shell_test.dart` | workspace-shell: Selection changes across areas | red |
| workspace-shell → Selection semantics survive the new layout | History and later rejected scan | `test/ui/shell_test.dart` | workspace-shell: History and later rejected scan | green |
| workspace-shell → Answer precedes the workspace | Answer first in both areas | `test/ui/shell_test.dart` | workspace-shell: Answer first in both areas | red |
| workspace-shell → Answer precedes the workspace | Missing item and long reason | `test/ui/shell_test.dart` | workspace-shell: Missing item and long reason | green |
| workspace-shell → Answer precedes the workspace | Price and stable normal height | `test/ui/shell_test.dart` | workspace-shell: Price and stable normal height | green |
| workspace-shell → Answer precedes the workspace | Found in raid sits beside the verdict | `test/ui/shell_test.dart` | workspace-shell: Found in raid sits beside the verdict | green |
| workspace-shell → Answer precedes the workspace | Provenance line | `test/ui/shell_test.dart` | workspace-shell: Provenance line | green |
| workspace-shell → Answer precedes the workspace | Provenance age moves on | `test/ui/shell_test.dart` | workspace-shell: Provenance age moves on | green |
| workspace-shell → Answer precedes the workspace | Price block with both prices | `test/ui/shell_test.dart` | workspace-shell: Price block with both prices | green |
| workspace-shell → Answer precedes the workspace | Long reason with Found in raid at 1300px | `test/ui/real_fonts_layout_test.dart` | workspace-shell: Long reason with Found in raid at 1300px | green |
| workspace-shell → Answer precedes the workspace | Price block without a Flea price | `test/ui/shell_test.dart` | workspace-shell: Price block without a Flea price | green |
| workspace-shell → Top bar keeps navigation and timers reachable | Wide navigation | `test/ui/shell_test.dart` | workspace-shell: Wide navigation | green |
| workspace-shell → Top bar keeps navigation and timers reachable | Narrow navigation and disabled timers | `test/ui/shell_test.dart` | workspace-shell: Narrow navigation and disabled timers | green |
| workspace-shell → Top bar keeps navigation and timers reachable | Anchored search results and explicit selection | `test/ui/shell_test.dart` | workspace-shell: Anchored search results and explicit selection | red |
| workspace-shell → Top bar keeps navigation and timers reachable | Wide tools alignment | `test/ui/shell_test.dart` | workspace-shell: Wide tools alignment | green |
| workspace-shell → Top bar keeps navigation and timers reachable | Tools reach the right edge on a very wide window | `test/ui/shell_test.dart` | workspace-shell: Tools reach the right edge on a very wide window | green |
| workspace-shell → Top bar keeps navigation and timers reachable | Segmented area switch | `test/ui/shell_test.dart` | workspace-shell: Segmented area switch | red |
| workspace-shell → Top bar keeps navigation and timers reachable | Three segments at 960 pixels | `test/ui/shell_quests_test.dart` | workspace-shell: Three segments at 960 pixels | red |
| workspace-shell → Top bar keeps navigation and timers reachable | Areas stay mounted | `test/ui/shell_quests_test.dart` | workspace-shell: Areas stay mounted | red |
| workspace-shell → Inspector preserves the workspace | Docked details | `test/ui/shell_test.dart` | workspace-shell: Docked details | green |
| workspace-shell → Inspector preserves the workspace | Resize with open details | `test/ui/shell_test.dart` | workspace-shell: Resize with open details | green |
| workspace-shell → Inspector preserves the workspace | Scanner history leads the inspector | `test/ui/shell_test.dart` | workspace-shell: Scanner history leads the inspector | green |
| workspace-shell → Inspector preserves the workspace | Initial inspector state follows window width | `test/ui/shell_test.dart` | workspace-shell: Initial inspector state follows window width | green |
| workspace-shell → Inspector preserves the workspace | Map inspector holds working lists | `test/ui/shell_test.dart` | workspace-shell: Map inspector holds working lists | green |
| workspace-shell → Inspector preserves the workspace | Quests without quest data | `test/ui/shell_test.dart` | workspace-shell: Quests without quest data | green |
| workspace-shell → Inspector preserves the workspace | Quests inspector follows the selection | `test/ui/shell_quests_test.dart` | workspace-shell: Quests inspector follows the selection | red |
| settings-page → Settings opens as a page | Open and go back | `test/ui/settings_page_shell_test.dart` | settings-page: Open and go back | green |
| settings-page → Settings opens as a page | Inspector hidden while open | `test/ui/settings_page_shell_test.dart` | settings-page: Inspector hidden while open | green |
| settings-page → Settings opens as a page | Switch area from Settings | `test/ui/settings_page_shell_test.dart` | settings-page: Switch area from Settings | green |
| settings-page → Settings opens as a page | Choose the area Settings was opened from | `test/ui/settings_page_shell_test.dart` | settings-page: Choose the area Settings was opened from | red |
| settings-page → Settings opens as a page | Item search from Settings | `test/ui/settings_page_shell_test.dart` | settings-page: Item search from Settings | green |
| settings-page → Settings opens as a page | Escape with an unsaved invalid edit | `test/ui/settings_page_shell_test.dart` | settings-page: Escape with an unsaved invalid edit | green |
| settings-page → Settings opens as a page | Map keys while Settings is open | `test/ui/settings_page_shell_test.dart` | settings-page: Map keys while Settings is open | green |
| settings-page → Settings opens as a page | Escape with a valid edit | `test/ui/settings_page_shell_test.dart` | settings-page: Escape with a valid edit | green |
| settings-page → Settings opens as a page | Scan while Settings is open | `test/ui/settings_page_shell_test.dart` | settings-page: Scan while Settings is open | green |
| settings-page → Settings opens as a page | Settings action while open | `test/ui/settings_page_shell_test.dart` | settings-page: Settings action while open | green |
| settings-page → Settings opens as a page | Back to Quests | `test/ui/settings_page_shell_test.dart` | settings-page: Back to Quests | red |

## 1. Write fence in local progress (manual-progress delta)

Design: **Menu and inspector → Write fence**, D6, Failure & Visibility. Tests run over the real `TaskLogProgressController` on an in-memory store whose append or read can be held by a `Completer`. Never use a fake that implements the guard itself.

- [ ] 1.1 Write the nine failing `manual-progress:` tests in `test/application/manual_progress_controller_test.dart`, plus the design's Write fence cases (1)–(8), including 6, 6b and 6c. Case 6c must assert that no `_failures` entry is left, through `failure(target)`, after a PvP → PvE → PvP round trip. Case 6 must assert that `failure(target)` reports the W1 failure while W1's first read is held. Case 4 must cover `ProgressBusy`. Verify they fail because the fence does not exist yet, not because of a compile error in unrelated code.
- [ ] 1.2 Add `ProgressWriteFence` and `WriteScope` to `lib/application/local_progress_access.dart`, and an optional `createdScope` to `ProgressFailure` in `lib/domain/local_progress_store.dart`. Add the optional fence to `appendManual`, `undo` and `redo` in `LocalProgressAccess` and `TaskLogProgressController`. Check the fence inside the serialised queue, before any wipe lookup or creation, and fail a mismatch with a new `ProgressScopeChanged`. Every other failure keeps its original type. Document each public API with `///`. Verify that `mise run analyze` is clean.
- [ ] 1.3 Update the five test fakes named in the design to accept the optional fence on `appendManual`, `undo` and `redo`: `test/application/manual_progress_controller_test.dart`, `test/application/progress_authority_test.dart`, `test/application/support/fake_progress_access.dart`, `test/ui/map_quests_section_test.dart` and `test/ui/settings/settings_your_progress_test.dart`. Verify that the existing tests in those files still pass.
- [ ] 1.4 In `ManualProgressController`, add `activeCycleId`, `projectionCurrent`, the mode epoch (`_modeEpoch`, incremented in `_onMode`) and `progressUnavailableReason`. Give `setTaskState` an optional fence and `undoOrRedo(target, {ShownChange? shown})`, both returning `Future<ProgressWriteOutcome>` (`written(ProgressScope)`, `failed(message, WriteScope, kind)`, `dropped`). Implement admission, with Retry skipping only `projectionCurrent`, and the shared-failure rule in `_perform`, which publishes only failures whose `WriteScope` is current. Verify that the 1.1 tests pass, flip the nine manual-progress rows green, and run `test/ui/settings/` unchanged to show that Settings is unaffected.
- [ ] 1.5 C9: confirm that the requirement "A fenced entry writes only to the wipe it was shown for" in `specs/manual-progress/spec.md` states the carried constraint (admission and queue checks, no failure on a scope change). Verify by reading the requirement text.

## 2. Quest view input and layout (pure)

Design: **Layout (normative)**, Node and edge styles, Resource Bounds.

- [ ] 2.1 Verify A3. Write the per-view dummy-slot and external-node count assertions for every trader view of `regular_tasks.json`, `pve_tasks.json` and `pvp-season_tasks.json` in `test/ui/quests/quest_tree_layout_test.dart`, using the fixture helper. If a measured figure differs from the design (Mechanic 72 local and 2 external, 42 without an edge; Ref's 18-quest chain; at most 4 dummy slots), record the measured value in the test. Stop and apply the drift rule only if it breaks a design decision.
- [ ] 2.2 Write failing tests for the layout rows of the test map in `test/ui/quests/quest_tree_layout_test.dart`: chain order, standalone grid, no chains, only an external prerequisite, the sparse and dense fallbacks, edges spanning several columns, and the Other link between two groups. Add the design's extra cases: a repeated pair with different statuses is one edge, counted once, and dashed only if both rows are; external IDs are in catalog order; and a dense fallback with external nodes, where band N includes them and header L excludes them. Verify they fail.
- [ ] 2.3 Implement `QuestViewInput` (one normalisation for listed traders and Other) and `layoutTraderQuests` in `lib/ui/quests/quest_tree_layout.dart`: layers, barycentre ordering, the gutter-crossing count against `SEGMENT_CAP` = 2,000 before any allocation, dummy slots and edge routing. Write C5 as the `///` doc comment on `layoutTraderQuests`. Verify that the 2.2 tests pass and flip their rows green.
- [ ] 2.4 Implement `layoutStandaloneGrid` with the per-segment geometry invariants from the design. Cubic endpoints sit on column boundaries, and the interior control points lie strictly inside the gutter. Write C10 as its `///` doc comment. Verify that the pure invariant assertions over every trader of the three fixture modes pass.
- [ ] 2.5 C2 and C11: confirm that the requirements "Nodes and edges never overlap" and "Oversized chains fall back to a grid" in `specs/quest-tree/spec.md` state the constraints. Verify by reading the requirement text.
- [ ] 2.6 Verify A4 without a timing assert. Time `layoutTraderQuests` for the largest fixture view in a throwaway profile-mode script outside the repository, and write the figure in the PR description. If one trader's layout is much over a frame (16 ms), stop: the Mechanism Ledger's "no layout cache" decision is drift.

## 3. Quest tree controller

Design: **Area states**, View-state transitions table (Flow & State Gaps), State & Ownership, search and reward filter.

- [ ] 3.1 Write failing tests in `test/application/quest_tree_controller_test.dart` for every controller row of the test map. Cover the chip order and the Other chip, per-mode view state with every row of the transitions table (including the PvP → PvE → PvP round trip, a wipe change, and a catalog that disappears and returns), search grouping with the 8-and-8 caps and the hint, the reward filter sums, "×?", per-trader counts and pruning on refresh, the path through another trader, the selected quest leaving the data, and the area-state order (noMode, loading, noData including an empty task list, invalid, ready). Verify they fail.
- [ ] 3.2 Implement `QuestTreeController` in `lib/application/quest_tree_controller.dart` over `CatalogController`, `ManualProgressController` and the existing `QuestGraph` and `QuestRewardIndex`. It owns the "Not saved" marks, keyed by fence and quest ID and written only from its own `ProgressWriteOutcome`s. Write C3 and C8 in its `///` class doc comment. Verify that the 3.1 tests pass and flip their rows green.
- [ ] 3.3 Write `test/application/quest_state_persistence_test.dart` over a file-backed `BlackgridDatabase` in a temp directory, closed and reopened as in `test/data/local_progress_store_test.dart:104-124`. Cover Survives a restart, Newer log record wins and Older log record loses. Verify that it fails before 3.2's write path exists and passes after it, then flip the three rows green. This proves the M11 exit criterion "a right-click state change goes through the event store, survives restart, and the newest wins".
- [ ] 3.4 C1, C4 and C7: confirm that the requirements "Nodes show the recorded quest state", "An invalid graph is an error only in Quests" and "Inspector shows the selected quest" in `specs/quest-tree/spec.md` state them. Verify by reading the requirement text.

## 4. Quests area UI

Design: **Node and edge styles**, **Menu and inspector**, **Keyboard and focus**, D1–D4, and the mockup `mockup/quest-tree.html` for appearance. Ember tokens come from `DESIGN.md`.

- [ ] 4.1 Builder note (round 8): before any appearance assertion, reconcile `specs/quest-tree/spec.md` ("Only the selected quest and focus SHALL use an Ember fill or outline") with the design's Path style ("Nodes on the path get the accent-line border"). Choose the reading that fits both, for example the path border uses the dimmer accent-line token and is not an Ember outline. If that holds and only wording changes, amend the spec under the drift rule as a clarification. If it would change behaviour, stop and ask the owner. Verify that the spec and design no longer contradict each other.
- [ ] 4.2 Write failing widget tests in `test/ui/quests/quests_screen_test.dart`. Cover switching trader, cross-trader nodes with "Open in" and the unknown trader label, path highlight and dimming, clearing the selection, states from the store (four glyphs, Unknown when unset), selection and filter together, trader with no match, refresh in the same mode (a chain-height change moves the grid), cycle in the data and its refresh fix (Map unaffected), progress file locked, the three separate read-failure cases, and the screen reader label. Trader with no match also covers the builder note: the kept scroll offsets are clamped to the new canvas's scroll extents. Verify they fail.
- [ ] 4.3 Implement `QuestsScreen`, the trader chip bar, the node and edge painters and the area-state banners under `lib/ui/quests/`. Verify that the 4.2 tests pass and flip their rows green.
- [ ] 4.4 Write failing tests in `test/ui/quests/quest_menu_test.dart` over a real in-memory store. Opening by right-click, the Menu key and Shift F10 puts focus on the first item. Cover Down and Enter picking, the disabled reasons, Mark or Clear failure with the "Not saved" mark and a toast with Retry (8 s, injected clock), Undo conflict and Undo storage failure, the first save creating the wipe and then failing, a scope change closing the menu, stale picks after a mode change and after a wipe change, Undo acting on the change the player saw, and Escape returning focus. Then implement the menu and toast wiring. Verify that the tests pass and flip their rows green.
- [ ] 4.5 Write failing tests in `test/ui/quests/quest_inspector_test.dart` for every inspector section, the unknown flags, the phase and quantity wordings, "Item not in item data", the unchecked-prerequisite note, and the path row naming two quests with different needed statuses and no unfinished count. Then implement `QuestInspector`. Verify that the tests pass and flip their rows green.
- [ ] 4.6 Write failing tests in `test/ui/quests/quest_keyboard_test.dart`: pure column-major order and neighbour picks over a multicolumn standalone-only grid and a branching graph, and a widget test where Home followed by repeated Down visits every node once. Then implement focus traversal. Verify that the tests pass and flip their rows green.
- [ ] 4.7 Write `test/ui/quests/quest_tree_geometry_test.dart` with `loadRealFonts()` at 960×720 and 1660×870 inside the real shell. Check every trader of the three fixture modes per segment, and draw a synthetic long wrapping name and an external node with a trader label and a reward badge. If the run is long, tag it `@Tags(['qualification'])` and say so in the PR. Verify that it passes, flip Every trader at both widths and Long quest name green, and confirm that this proves the M11 exit criterion "no node/edge overlap at 960 px and full width".

## 5. Shell and Settings integration

Design: D1, D4, C6, C12, and the workspace-shell and settings-page deltas.

- [ ] 5.1 Write failing tests in `test/ui/shell_quests_test.dart`: three segments at 960 and 1660, areas stay mounted, the inspector content per area, selection continuity across all three areas, search picking by keyboard at 960×720 (the list fits and Down reaches the last result), and Ctrl F working only in Quests and doing nothing while Settings is open. At 960×720, Shift F10 on a quest, Show details by keyboard and Escape return focus to that quest. Update the changed rows in `test/ui/shell_test.dart` (Selection changes across areas, Answer first in both areas, Anchored search results and explicit selection, Segmented area switch) and `test/ui/settings_page_shell_test.dart` (Choose the area Settings was opened from, Back to Quests). Verify that they fail.
- [ ] 5.2 Add Quests as the third segment in `lib/ui/shell.dart` next to Map and Scan, keep the answer strip above it (C12), mount it like the other areas, and add "Back to Quests" to Settings. Verify that the 5.1 tests pass and flip their rows green.
- [ ] 5.3 C6: write the constraint as a `///` doc comment on `QuestsSection` in `lib/ui/map_quests_section.dart`, and confirm that `test/ui/map_quests_section_test.dart` still passes. C12: confirm that the requirement "Answer precedes the workspace" in `specs/workspace-shell/spec.md` states it. Verify by reading both.
- [ ] 5.4 Re-run the `green` rows of the test map unchanged: `test/ui/shell_test.dart`, `test/ui/real_fonts_layout_test.dart` and `test/ui/settings_page_shell_test.dart`. Verify that they pass with no edits to those tests' expectations.

## 6. Design system record and final checks

- [ ] 6.1 Write DESIGN.md extension X15, "Quests area" (layout, node anatomy and states, edge styles, menu, area states, the fallback grid), and update X10, X11 and X12 for three areas ("Back to Map", "Back to Scanner" or "Back to Quests"). Keep the wording consistent with 4.1's reconciliation. Verify against the design's D7 and the mockup.
- [ ] 6.2 Run `mise run analyze` and `mise run test`, and confirm that every test map row is `green` except the `[user]` row. Verify with the command output.
- [ ] 6.3 [user] The owner opens Blackgrid with their own progress, switches to Quests, and checks against Escape from Tarkov's in-game quest list that the tree's chains, recorded states and unlock paths match their quest state for at least two traders. Agents never launch or touch the game for this, and the result stays unverified until the owner reports it.

## Workflow follow-up

- Show the Decision summary table from `design.md` to the owner at the start of apply.
- Pre-ship review, PR, archive and the M11 close follow the Specwright skills. The M11 user-checked exit criterion is judged at the milestone close, as the proposal says.
