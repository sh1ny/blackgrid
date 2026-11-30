# Quest tree

## Why

M11 change 3 is the view on change 2's quest graph rules. The player sees each trader's quests as a prerequisite graph and selects a quest to trace the path that unlocks it. A search finds the quests that reward an item, and right-click sets a quest's state by hand. The owner asked for this to be a third area beside Map and Scanner (2026-11-30: "Quests should become a third button, next to Map and Scan. Have the design be based around that.").

It advances two agent-checked M11 exit criteria:
- A right-click state change goes through the event store, survives a restart, and the newest change wins. A controller test over a real file-backed store proves this.
- Layout tests with the real fonts show that tree nodes and edges don't overlap at 960 px wide and at full width.

Fixture tests prove that tracing a path and the reward search give the right quests for the data. At the M11 close (`openspec/roadmap.md`, M11 exit criteria), the owner checks the tree against their in-game quest state alongside suggestions and goals. The in-game check has not been run.

## What Changes

- Add a third area, **Quests**, to the top bar's area switch after Map and Scanner. The answer strip, top bar, inspector toggle, status bar and Settings behave in Quests as they do in the other two areas.
- The Quests area has a toolbar with one chip per trader and a "Find quest or reward item" field. Below it a graph pane shows the selected trader's quests. Its prerequisite chains are drawn left to right, biggest first, and the quests with no prerequisite and no dependent sit in a "Standalone" grid. Edges run only in the gaps between columns, so a line never crosses a quest.
- A prerequisite from another trader shows as a dashed node in the dependent trader's view, labelled with its trader. "Open in <trader>'s quests" jumps to it.
- Selecting a quest highlights its unlock path in Ember and dims the rest. The inspector shows the quest's state, unlock path, what it unlocks, its start and finish item rewards, and its Kappa and Lightkeeper tags.
- The search finds quests by name and reward items by name. Picking an item sets a filter chip that marks the quests rewarding it, counts matches on each trader chip and lists them in the inspector.
- Right-click, the Menu key or Shift F10 opens a menu to mark a quest started, finished or failed, clear its state, or undo the last manual change. Each choice writes through the existing manual-progress controller and event store. The newest change wins, and game logs can change it later.
- Each node shows the recorded state only: Unknown, Started, Finished or Failed. Whether a quest is available now belongs to change 4.
- The loading, no-data, no-mode, invalid-graph, progress-unreadable and empty-trader states each have explicit wording. An invalid graph shows an error only in the Quests area (ADR-0053).
- Add DESIGN.md extension X15 for the Quests area, and update X10, X11 and X12 for three areas.

## Capabilities

### New Capabilities

- `quest-tree`: The Quests area: trader graph layout, path highlight, cross-trader nodes, quest and reward search, state menu, inspector content, empty and error states, and keyboard access.

### Modified Capabilities

- `workspace-shell`: The area switch gains Quests. The answer strip and the inspector cover the third area.
- `settings-page`: "Back to Quests" and the area switch close Settings to Quests as they do to Map and Scanner.
- `manual-progress`: an entry can carry a fence naming the mode and wipe it was made for, and a fenced entry is dropped when the active wipe changed. Entries without a fence behave as before.

## Impact

- New UI under `lib/ui/quests/`, plus a pure layout module and an area controller. `lib/ui/shell.dart` gains the third segment, the IndexedStack child and inspector content.
- Reads `QuestGraph`, `QuestRewardIndex` and catalog task facts from `packages/blackgrid_progress`. That package does not change.
- Writes go through `ManualProgressController.setTaskState` and `undoOrRedo` (`lib/application/manual_progress_controller.dart`). Quests passes a write fence, so `LocalProgressAccess.appendManual`, `undo` and `redo` gain an optional fence, a failed result can report a wipe the call created, and the controller's write methods return an outcome: written with the committed scope, failed with the scope the write used, or dropped. Unfenced callers such as Settings are unchanged. There is no new store, event kind or persisted state.
- DESIGN.md gains X15, and X10, X11 and X12 change. No new ADR is needed: ADR-0041, 0046 and 0053 already govern the store, the authority and the graph failure seam.
- No new dependency, network request or background work.

## Decision Making

DECISION_MAKING: important
Source: setting

The questions for S2, S3 and D1–D4 went to the owner through the coordinator, with the mockup. The owner picked the recommended option for each (item 195) and confirmed the mockup's other choices: dashed nodes for other traders' prerequisites, the right-click menu and the banners. The owner approves the whole design before apply.

| # | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|
| S1 | Quests is a third area, a segment after Map and Scanner. | A tab inside Map's inspector, or a Settings page. | High: shell navigation, specs and DESIGN.md change. | Yes: changes what users see. | user ("Quests should become a third button, next to Map and Scan.") |
| S2 | Nodes show the recorded state only (Unknown, Started, Finished, Failed). Availability and "finishable now" stay in change 4. | Mark available and locked quests now. | Medium: node styles and change 4's scope shift. | Yes: binds M11's change split. | user (owner, item 195) |
| S3 | One search finds quest names and reward items. A reward pick becomes a filter chip. | Reward-item search only. | Low: the field's result groups change. | Yes: changes what users see. | user (owner, item 195) |
| S4 | The Map inspector's Quests checklist (change 1) stays as it is. The area adds a view and does not move the checklist. | Move the checklist into the Quests area. | Medium: Map workflows change. | No | agent |
| S5 | Kappa and Lightkeeper appear only as per-quest tags. Counts and loyalty stay in change 5. | Show goal counts in the area header. | Low. | No | agent |

### Branch gate

The pinned `sw` 0.39.1 reported interface 3. The dispatch authorized the manual check for this Orca worktree. `sw vcs state` reported `feat/add-quest-tree` clean and not on main. `sw vcs fetch-main --login KintsugiBot` returned `origin/main`. `HEAD`, `main` and `origin/main` all pointed to `55a102cf`. Neither the active changes nor the archive held a change of this name. The planning repo is this repo. No branch switch was needed.

### Owner-approved plan amendments

- Move the two-trader in-game check to the M11 close, without recording a pass (item 195: "Into M11's close check").
- Run the real-shell geometry tests after Quests is mounted in the shell, with unchanged coverage (item 195: "Yes, move it").

## Release Notes

Blackgrid has a Quests area beside Map and Scanner. It draws each trader's quests as a prerequisite graph and traces the path that unlocks a quest. It finds the quests that reward an item, and right-click sets a quest's state.

### Added

- Quests area: each trader's quests as a prerequisite graph, with the unlock path of the selected quest highlighted and prerequisites from other traders shown in place.
- Search for a quest by name, or for an item to see every quest that rewards it.
- Right-click a quest to mark it started, finished or failed, clear it, or undo the last change. The newest change wins, and the game logs can still update it.
