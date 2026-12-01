# quest-tree Specification

## Purpose
The Quests area draws each trader's quests as a prerequisite graph. The player can trace the path that unlocks a quest, find the quests that reward an item, and set a quest's recorded state by hand.

## Requirements

### Requirement: Quests area shows one trader's quests
The Quests area SHALL show a chip per trader with its number of quests. One chip is current. The graph pane SHALL show that trader's quests under the trader's name, with counts of quests in chains, standalone quests and quests from other traders. The current trader SHALL start as the first chip.

#### Scenario: Default trader on first show
- **GIVEN** the regular-mode catalog is loaded
- **WHEN** the player opens Quests for the first time in the session
- **THEN** the first trader chip in catalog order is current, its quest count matches the catalog, and the pane title shows that trader's name

#### Scenario: Switching trader keeps the area
- **WHEN** the player picks Mechanic, opens Map, then returns to Quests
- **THEN** Mechanic is still current, and the graph pane keeps its scroll position and selected quest

### Requirement: Every quest is under one trader chip
The chips SHALL be the traders the effective mode's catalog lists that have at least one quest, in catalog order, then a final Other chip for quests whose trader is missing or not listed. Every quest SHALL be under exactly one chip.

#### Scenario: Quest with no trader
- **GIVEN** the catalog has a quest without a trader and a quest whose trader is not in the catalog's trader list
- **WHEN** the area shows its chips
- **THEN** a final "Other" chip lists both with their edges, and no quest is left out of every chip

#### Scenario: Link between two groups under Other
- **GIVEN** a quest with no trader needs a quest whose trader is not listed
- **WHEN** the Other chip is current
- **THEN** both quests are drawn as Other's own quests, joined by one edge, in catalog order

#### Scenario: Search reaches an Other quest
- **WHEN** the player picks from search a quest whose trader is not listed
- **THEN** the Other chip becomes current and the quest is selected and visible

### Requirement: Quests view state is kept per mode
The current trader, selected quest, focused quest and reward filter SHALL be kept per game mode for the session and SHALL NOT be persisted. A mode change SHALL show the new mode's state, pruned against its catalog.

#### Scenario: Current trader missing after a mode change
- **GIVEN** the current trader has no entry in the new mode's catalog
- **WHEN** the effective mode changes
- **THEN** the first chip of the new mode becomes current and no selection or reward filter from the old mode is shown

#### Scenario: Mode round trip
- **GIVEN** in PvP, Mechanic is current, Airmail is selected and a reward filter is active
- **WHEN** the mode changes to PvE and back to PvP with the same catalog
- **THEN** Mechanic is current, Airmail is selected and the filter is active again

### Requirement: Trader graph separates chains from standalone quests
The pane SHALL draw each connected group of a trader's quests as a chain read left to right, with every prerequisite in an earlier column than the quests that need it. Chains SHALL be ordered by size, largest first, with ties in catalog order. Quests with no prerequisite and no dependent in the view SHALL sit in a "Standalone" grid below the chains, in catalog order, wrapping to the pane width.

#### Scenario: Prerequisite order in a chain
- **WHEN** the regular-mode Mechanic view is drawn
- **THEN** every edge runs from a quest in an earlier column to a quest in a later column, and the Gunsmith chain reads Part 1 to Part 13 left to right

#### Scenario: Standalone quests
- **WHEN** a trader view has quests with no edge in that view
- **THEN** they appear only in the Standalone grid, under a label that gives their count, and the grid needs no horizontal scrolling at 960 by 720 logical pixels

#### Scenario: Trader with no chains
- **GIVEN** a trader whose view has no edge: no quest needs another of its quests or a quest from another trader
- **WHEN** that trader is current
- **THEN** no chain section is drawn and every quest is in the Standalone grid

#### Scenario: Only an external prerequisite
- **GIVEN** a quest whose only prerequisite belongs to another trader
- **WHEN** its trader is current
- **THEN** the quest and the external node form a chain and the quest is not in the Standalone grid

### Requirement: Oversized chains fall back to a grid
When drawing a trader view's links would need more than 2,000 gutter crossings, the pane SHALL draw every quest of that view, its own and other traders', in one "All quests" grid with no edges and say "Too many links to draw for <trader>. The unlock path is in the inspector." This SHALL replace the chain and Standalone layout and their header counts for that view.

#### Scenario: Sparse long chain
- **GIVEN** a trader view of 100 quests in one chain whose second quest is also a prerequisite of every later quest except its direct dependent
- **WHEN** that trader is current
- **THEN** all 100 quests are in the grid, no edge is drawn, the notice is shown, and selecting a quest still lists its path in the inspector

#### Scenario: Dense two-column view
- **GIVEN** a trader view where 40 of its quests each need the same 60 quests from other traders
- **WHEN** that trader is current
- **THEN** the view falls back to the grid with the notice, the header says the links are not drawn, the header's quest count excludes quests from other traders, and the grid's count includes them

### Requirement: Nodes and edges never overlap
The drawing SHALL keep every quest node, section label and edge apart: no two nodes overlap, no edge passes through a node, and an edge touches only its own two nodes at their facing sides. Quest names that do not fit SHALL be shortened with an ellipsis inside the node, and the full name SHALL be available as a tooltip and in the inspector. This SHALL hold with the real Geist and Literata fonts at 960 by 720 and 1660 by 870 logical pixels.

#### Scenario: Every trader at both widths
- **GIVEN** the frozen regular, PvE and PvP-season quest data and the real fonts
- **WHEN** each trader's graph is laid out in the area at 960 by 720 and at 1660 by 870 logical pixels
- **THEN** no two node rectangles intersect, no edge's drawn bounds cross a node other than its endpoints, no section label intersects a node, and every name's painted text lies inside its node

#### Scenario: Edge spanning several columns
- **GIVEN** a quest whose prerequisite is two or more columns earlier
- **WHEN** the edge is drawn
- **THEN** it passes through free slots in the columns between, and those slots hold no node

#### Scenario: Long quest name
- **WHEN** a quest name needs more than two lines at the node width
- **THEN** the node shows two lines ending in an ellipsis, its height does not change, and hovering the node shows the full name

### Requirement: Prerequisites from other traders appear in place
A prerequisite owned by another trader SHALL appear in the dependent trader's view as a node with a dashed border. The node SHALL show the owning trader's name above the quest name. Choosing "Open in <trader>'s quests" SHALL switch to that trader, select the quest and scroll it into view.

#### Scenario: Cross-trader prerequisite
- **GIVEN** Mechanic's Airmail needs Therapist's Quality Standard
- **WHEN** Mechanic is current
- **THEN** Quality Standard is a dashed node labelled "Therapist" with an edge to Airmail, and Mechanic's chip count does not include it

#### Scenario: Opening the owning trader
- **WHEN** the player chooses "Open in Therapist's quests" on that node
- **THEN** Therapist becomes current, Quality Standard is selected and fully visible in the pane

#### Scenario: Owning trader not in the catalog
- **GIVEN** an external prerequisite whose trader has no catalog entry
- **WHEN** it is drawn
- **THEN** the label reads "Other trader" and the open action is absent

### Requirement: Selecting a quest traces its unlock path
Selecting a quest SHALL mark it as selected, mark the members of its unlock path drawn in the current view and the edges between them in the selection colour, and dim the other quests and edges. The inspector SHALL list the full known path across traders. Only the selected quest SHALL use Ember fill. Path nodes SHALL use a 1 px Ember Thread border, distinct from the 2 px offset Ember outline reserved for focus. Escape or a click on empty canvas SHALL clear the selection.

#### Scenario: Path highlight
- **WHEN** the player selects Gunsmith Part 13
- **THEN** Parts 1 to 12 and the 12 edges from Part 1 up to Part 13 (11 between Parts 1 and 12, and the edge into Part 13) are marked as the path, Part 13 is marked selected, and every other node and edge is dimmed

#### Scenario: Path through another trader
- **GIVEN** A and B belong to Prapor, C belongs to Mechanic, and A unlocks B, which unlocks C
- **WHEN** C is selected in Mechanic's view
- **THEN** B and the edge B to C are marked as path, A is not drawn, and the inspector lists A then B, each with "Prapor" and A with "in Prapor's quests"

#### Scenario: Unknown prerequisites on the path
- **GIVEN** the selected quest, or a quest on its path, has an unknown prerequisite list
- **WHEN** the inspector shows the path
- **THEN** it lists the known part and a note naming the quests whose prerequisites are not known, and never says the quest has no prerequisite

#### Scenario: Clearing the selection
- **GIVEN** a quest is selected
- **WHEN** the player presses Escape with no menu open, or clicks empty canvas
- **THEN** no quest is selected and no path dimming remains; with a reward filter active, the filter dimming returns

#### Scenario: Selected quest leaves the data
- **GIVEN** a quest is selected
- **WHEN** a catalog refresh removes that quest, or moves it to another trader so it is no longer drawn in the current view
- **THEN** the selection clears and no path stays marked

### Requirement: Nodes show the recorded quest state
Each node SHALL show its quest's recorded state from local progress as a glyph: Unknown (no record), Started, Finished or Failed. Finished nodes SHALL recede, and Failed nodes SHALL carry the error colour. The node SHALL NOT claim a quest is available, locked or finishable, and the state glyphs SHALL NOT be reused for any future availability mark. A legend in the pane header SHALL name the four states and the dashed other-trader node.

#### Scenario: States from the store
- **GIVEN** progress records one quest started from logs, one finished by hand and one failed
- **WHEN** their trader is shown
- **THEN** their nodes show the Started, Finished and Failed glyphs, and every quest with no record shows Unknown

#### Scenario: Cleared state
- **GIVEN** a quest's newest record is a clear
- **WHEN** its node is drawn
- **THEN** it shows Unknown

### Requirement: Search finds quests and reward items
The area's search field SHALL list matching quests by name and matching items that some quest rewards, as two labelled groups. Picking a quest SHALL make its trader current, select it and scroll it into view. Picking an item SHALL apply a reward filter. Typing SHALL NOT change the answer strip, the selected item or history. Ctrl F SHALL focus the field while Quests is shown.

#### Scenario: Quest result in another trader
- **WHEN** the player types "airmail" and picks the quest
- **THEN** Mechanic becomes current, Airmail is selected and visible, and the field clears

#### Scenario: Item result
- **WHEN** the player types "ms2000" and picks the MS2000 marker
- **THEN** the reward filter for that item is applied and the field clears

#### Scenario: No match
- **WHEN** the query matches no quest and no rewarded item
- **THEN** the list says "No quest or reward item matches" and nothing is selected

#### Scenario: Item that no quest rewards
- **WHEN** the query matches an item only in the item catalog and no quest rewards it
- **THEN** it does not appear in the item group

### Requirement: Search results work by keyboard
Down, Up and Enter SHALL move through and pick results in both groups. The results list SHALL fit in the window below the field and scroll when it is longer.

#### Scenario: Picking by keyboard at 960 pixels
- **GIVEN** the window is 960 by 720 and a query fills both groups
- **WHEN** the player presses Down until the last result and then Enter
- **THEN** every result was visible when active, and the last one is picked

### Requirement: Reward filter marks the quests that reward an item
The reward filter SHALL show a chip "Rewards <item> · N quests" with a clear button. It SHALL badge every rewarding quest in the view with the summed quantity and, while no quest is selected, dim the rest. Each trader chip SHALL show its number of matching quests, and the pane SHALL scroll to the first match. With no quest selected, the inspector SHALL list all matches by trader, each grant with its phase and quantity.

#### Scenario: Filter across traders
- **WHEN** the filter for an item rewarded by 10 quests is applied
- **THEN** the chip reads "Rewards <item name> · 10 quests", the trader chips' match counts add up to 10, and the inspector lists all 10 by trader

#### Scenario: Quantity unknown
- **GIVEN** a quest that grants the item once on start with quantity 1 and once on finish with an unknown quantity
- **WHEN** it is badged and listed
- **THEN** the badge reads "×?", the inspector lists "On start ×1" and "On finish, amount unknown", and the quest counts once on its trader chip

#### Scenario: Selection and filter together
- **GIVEN** a reward filter is active
- **WHEN** the player selects a quest, then clears the selection
- **THEN** while selected, path dimming applies and badges stay on every match; after clearing, the non-matching quests dim again

#### Scenario: Trader with no match
- **GIVEN** a reward filter is active
- **WHEN** the player picks a trader with no matching quest
- **THEN** the pane does not scroll and its header reads "No quests from <trader> reward <item>"

#### Scenario: Unknown reward phase
- **GIVEN** a quest whose start rewards are unknown
- **WHEN** a filter is applied
- **THEN** that quest is not counted as a match from its start rewards, and its inspector Rewards section says "Start rewards are not known"

#### Scenario: Clearing the filter
- **WHEN** the player clears the chip, or picks a quest from search
- **THEN** no reward badge or filter dimming remains, and the trader chips lose their match counts; a selected quest keeps its path dimming

### Requirement: The quest menu sets a quest's state by hand
Right-click, the Menu key or Shift F10 on a quest SHALL select it and open a menu. The menu shows the quest's name and state with its source, then: Mark started, Mark finished, Mark failed (a check on the current state), Clear state, the undo or redo of the newest manual change when that change is the winner, "Open in <trader>'s quests" for external quests, and Show details. A footnote says the game logs can change the state later.

#### Scenario: Marking a quest finished
- **WHEN** the player chooses Mark finished on an Unknown quest
- **THEN** a manual finished record is appended through local progress, the node shows "Saving…" until it is written, then shows Finished, and the menu's header reads "Finished · Set by hand" when reopened

#### Scenario: Clear and undo
- **GIVEN** the quest's winner is a manual Finished record
- **WHEN** the player chooses Clear state, then reopens the menu and chooses Undo last change
- **THEN** the node shows Unknown after the clear and Finished after the undo

#### Scenario: Mark or Clear fails
- **WHEN** appending a Mark or Clear record fails, from the menu or the inspector
- **THEN** the node and the inspector keep the previous state with a "Not saved" mark, and a toast reads "Couldn't save <quest>: <message>" with Retry, which repeats the same Mark or Clear in the same mode and wipe

#### Scenario: Undo conflict
- **WHEN** Undo last change fails because the newest record changed
- **THEN** a toast reads "Couldn't undo <quest>: <message>" with no Retry and no "Not saved" mark, and reopening the menu offers the actions for the new newest record

#### Scenario: Undo storage failure
- **WHEN** Undo last change fails because local progress could not be written
- **THEN** a toast reads "Couldn't undo <quest>: <message>", nothing changes, and the menu offers Undo last change again while local progress is still usable, or shows it disabled with the reason when it is not

#### Scenario: First save creates the wipe, then fails
- **GIVEN** PvE has no wipe
- **WHEN** Mark started creates PvE's wipe and then fails to save the record, and local progress is still usable
- **THEN** the "Not saved" mark and the toast appear, and Retry is accepted even before that wipe's progress has been read, and saves the record into that new wipe once the read ahead of it finishes

#### Scenario: Scope changes while the menu is open
- **GIVEN** the menu is open for a quest in PvP
- **WHEN** the game mode, the active wipe or the catalog changes before a pick
- **THEN** the menu closes and no record is appended

#### Scenario: Stale pick after a mode change
- **GIVEN** a Mark from the PvP menu is waiting behind another write
- **WHEN** the effective mode changes to PvE before it runs, even if it changes back to PvP before then
- **THEN** no record is appended in either mode

#### Scenario: Undo acts on the change the player saw
- **GIVEN** the menu offers Undo last change for a manual Finished record
- **WHEN** a newer record replaces it before the pick takes effect
- **THEN** nothing is undone or redone, and the menu shows the new record's actions when reopened

#### Scenario: Stale pick after a wipe change
- **GIVEN** PvP's active wipe changed and the progress read for the new wipe has not finished
- **WHEN** a pick, an inspector control or a Retry made for the old wipe is submitted
- **THEN** no record is appended to either wipe, and no failure, mark or Retry appears for the new wipe

#### Scenario: Entries disabled
- **GIVEN** local progress gives a reason entries cannot be made
- **WHEN** the menu opens
- **THEN** the state items and Clear are disabled, and the footnote shows that reason

#### Scenario: Escape returns focus
- **WHEN** the menu is open and the player presses Escape
- **THEN** the menu closes, focus returns to the quest's node, and the quest stays selected

### Requirement: Manual states persist and the newest change wins
A state set in the Quests area SHALL be the same record as one set in Settings' Your progress panel. It SHALL survive a restart. A newer record, manual or from game logs, SHALL replace it.

#### Scenario: Survives a restart
- **GIVEN** the player marks a quest started in the Quests area
- **WHEN** the app restarts over the same progress database
- **THEN** the quest shows Started with the source "Set by hand"

#### Scenario: Newer log record wins
- **GIVEN** a quest was marked finished by hand
- **WHEN** a later game-log record says it failed
- **THEN** the node shows Failed with the source "From game logs"

#### Scenario: Older log record loses
- **GIVEN** a quest was marked started by hand after a log record said it failed
- **WHEN** progress is reread
- **THEN** the node still shows Started from "Set by hand"

### Requirement: Inspector shows the selected quest

With Quests shown, the inspector SHALL show the selected quest's name, trader, Kappa and Lightkeeper tags, state with source and controls, unlock path, the quests it unlocks with the status each needs, and its start and finish item rewards. An unknown flag SHALL read "not checked" with a dashed tag. If Lightkeeper requirements are unavailable for the mode, its tag SHALL read "Lightkeeper: not checked" with a dashed border, not "Lightkeeper: not required". With no selection and no reward filter it SHALL say "No quest selected". Goal counts and trader loyalty SHALL appear in the Progress pane, not in the inspector or the Tree pane.

#### Scenario: Full details
- **WHEN** Gunsmith Part 13 is selected
- **THEN** the inspector lists 12 quests before it in unlock order, each with its recorded state and "needed finished", what it unlocks, and its rewards by phase

#### Scenario: Unknown flags and rewards
- **GIVEN** a quest with an unknown Kappa flag and unknown finish rewards
- **WHEN** it is selected
- **THEN** the Kappa tag reads "Kappa: not checked" with a dashed border, and the finish rewards read "Finish rewards are not known"

#### Scenario: Lightkeeper requirements are unavailable
- **WHEN** a quest flagged false for Lightkeeper is selected and no quest in that mode is flagged true
- **THEN** its Lightkeeper tag reads "Lightkeeper: not checked" with a dashed border, not "Lightkeeper: not required"

#### Scenario: Reward item missing from item data
- **GIVEN** a reward item ID with no entry in the item catalog
- **WHEN** the rewards are listed
- **THEN** the row reads "Item not in item data" instead of a name

#### Scenario: Prerequisite needing a status other than finished
- **WHEN** an unlock edge accepts only active or failed
- **THEN** its edge is dashed, and the inspector row says "needs it active" or "needs it failed"

### Requirement: Unlock path rows show the status each quest needs
Each row of the inspector's unlock path SHALL show the quest's recorded state and the status the path needs from it. The path SHALL NOT show a count of unfinished quests.

#### Scenario: Path needs different statuses
- **GIVEN** Out of Curiosity needs Chemical Part 4 active and Loyalty Buyout needs it failed
- **WHEN** a quest whose path holds both is selected
- **THEN** Chemical Part 4's row names each quest with the status it needs, and no count of unfinished quests is shown

### Requirement: Area states explain missing data
When it cannot draw a graph, the area SHALL say why in the pane, with the trader chips and search disabled. While the catalog loads it reads "Loading quest data". With no task data for the mode it reads "No quest data for <mode> yet" with an "Open item data in Settings" action. With an unknown mode it reads "Choose a game mode". A trader with no quests reads "No quests from <trader> in <mode>".

#### Scenario: No quest data
- **GIVEN** the effective mode has no task catalog
- **WHEN** Quests is shown
- **THEN** the pane reads "No quest data for PvP yet", and its action opens Settings at Item and map data

#### Scenario: Unknown mode
- **GIVEN** the game mode is unknown
- **WHEN** Quests is shown
- **THEN** the pane reads "Choose a game mode", and no chips or graph appear

#### Scenario: Loading
- **WHEN** a mode change is waiting for its catalog
- **THEN** the pane reads "Loading quest data" and the previous mode's graph is not shown

#### Scenario: Catalog with no quests
- **GIVEN** the mode's catalog loads with an empty task list
- **WHEN** Quests is shown
- **THEN** the pane reads "No quest data for <mode> yet" with its Settings action, and no chips appear

#### Scenario: Refresh in the same mode
- **WHEN** a refresh of the current mode's catalog is in progress
- **THEN** the current graph stays drawn until the new data arrives

### Requirement: An invalid graph is an error only in Quests
When the mode's quest graph cannot be built, the area SHALL show an error banner "Quest prerequisites in this data can't be drawn". The banner gives the cause in plain words, says prices, item advice and quest progress are not affected, and offers "Open item data in Settings". Map, Scanner, the answer strip and Settings' progress panel SHALL keep working.

#### Scenario: Cycle in the data
- **GIVEN** the catalog's prerequisites form a cycle
- **WHEN** Quests is shown
- **THEN** the error banner shows with the cycle cause, no graph is drawn, and switching to Map shows the map and its quest checklist as before

#### Scenario: Data fixed by a refresh
- **GIVEN** the error banner is shown
- **WHEN** a refresh brings a valid catalog for the same mode
- **THEN** the banner disappears and the current trader's graph is drawn

### Requirement: Unreadable progress keeps the graph
When local progress cannot be read for the mode, the area SHALL still draw the graph, show every quest as Unknown, and show a warning banner "Progress can't be read for <mode>" with the reason. State changes SHALL be disabled until progress can be read.

#### Scenario: Progress file locked
- **GIVEN** local progress reports it could not be loaded
- **WHEN** Quests is shown
- **THEN** the graph is drawn, every node shows Unknown, the warning banner gives the reason, and the menu's state items are disabled

#### Scenario: Read fails after a known state
- **GIVEN** a quest is shown Finished
- **WHEN** the next progress read fails, and a later read succeeds
- **THEN** the node, inspector, path rows and reward rows show Unknown with the banner while the read is failing, and Finished again after the good read

### Requirement: Keyboard reaches every quest and action
The graph SHALL be one tab stop from which every quest can be reached by keyboard. Down and Up step through all quests column by column, top to bottom, and Home and End go to the first and last. Right and Left follow an edge to the nearest dependent or prerequisite, or else move to the nearest quest in the next or previous column. Enter or Space selects. The trader chips SHALL be one tab stop.

#### Scenario: Moving along a chain
- **GIVEN** the graph has focus on Gunsmith Part 3
- **WHEN** the player presses Right, then Left twice
- **THEN** focus moves to Part 4, back to Part 3, then to Part 2, and each focused node shows the focus outline and is scrolled into view

#### Scenario: Every quest reachable
- **GIVEN** a trader with a branching chain and a Standalone grid of several columns
- **WHEN** the player focuses the graph, presses Home, then presses Down repeatedly
- **THEN** focus visits every quest exactly once before it stops at the last one

#### Scenario: No neighbour
- **GIVEN** focus is on a quest in the rightmost column
- **WHEN** the player presses Right
- **THEN** focus stays on that quest

### Requirement: Quest menu and labels work without a pointer
The Menu key or Shift F10 SHALL open the quest menu with focus on its first enabled item, and arrow keys and Enter SHALL pick an item. Each node SHALL announce its name, trader if external, and state.

#### Scenario: Picking by keyboard
- **WHEN** the player presses Shift F10 on a quest, then Down to Mark finished and Enter
- **THEN** a manual finished record is appended for that quest

#### Scenario: Screen reader label
- **WHEN** focus reaches Therapist's Quality Standard in Mechanic's view
- **THEN** its label reads "Quality Standard, Therapist, Unknown"

### Requirement: Quests has a Progress view

Quests SHALL open on Tree by default and offer Progress next to it. Progress SHALL show goal requirements and counts when available, followed by trader loyalty for the effective mode. Switching views SHALL preserve the tree's trader, selection, reward filter and scroll position. Progress SHALL NOT show Tree's toolbar or offer edits to quest state or trader loyalty. The manual Lightkeeper access control is the only progress edit in this view.

#### Scenario: Switch views and return
- **GIVEN** a quest is selected in Tree and its canvas is scrolled
- **WHEN** the player opens Progress and then returns to Tree
- **THEN** Progress displays the Kappa, Lightkeeper and loyalty sections, and Tree returns to the same selection and scroll position

#### Scenario: Missing catalog
- **WHEN** Progress has no catalog for the effective mode
- **THEN** it says why rather than showing counts or trader levels for another mode

#### Scenario: Unreadable progress with catalog data
- **WHEN** Progress has the effective mode's catalog but its progress read fails
- **THEN** the available catalog counts are still visible but finished counts and current loyalty are unknown, with a reason explaining that progress could not be read

#### Scenario: The graph cannot be drawn
- **WHEN** a prerequisite cycle makes Tree unavailable but the current mode's catalog and progress are present
- **THEN** Progress still shows the goal requirements and trader rows drawn from those inputs

#### Scenario: Graph error and unreadable progress
- **WHEN** a prerequisite cycle makes Tree unavailable and the current mode's progress read has failed
- **THEN** Progress shows available catalog required and unchecked counts, unknown finished counts and current loyalty, and the progress-unavailable reason

### Requirement: Quest navigation from Progress returns to Tree

When Progress is shown, Ctrl F or an inspector action that opens a quest SHALL show Tree before focusing search or revealing the quest. Switching to Progress without invoking navigation SHALL NOT move focus into Tree.

#### Scenario: An inspector quest link returns to Tree
- **GIVEN** Progress is shown and the inspector shows a quest-opening action
- **WHEN** the player chooses it
- **THEN** Quests shows Tree with the action's trader and quest selected and the quest revealed

#### Scenario: Ctrl F returns to Tree
- **GIVEN** Progress is shown and the quest catalog is ready
- **WHEN** the player presses Ctrl F
- **THEN** Quests shows Tree with its quest search focused

#### Scenario: An ordinary switch keeps Tree hidden
- **WHEN** the player switches to Progress without invoking Tree navigation
- **THEN** Tree's toolbar and canvas are hidden and Tree cannot receive keyboard focus

### Requirement: Loyalty lists requirements without verifying standing

For each trader with multiple catalog levels, Progress SHALL show the recorded level and, if there is a known target, the next level's required player level and standing. It SHALL show when the level is unknown or there is no next level. Standing SHALL be labelled unchecked, never met. Progress SHALL NOT show money spent or offer a standing editor.

#### Scenario: Next level requirements are readable
- **WHEN** the fixture has loyalty 1 and level 2 needs player level 15 and standing 0.20
- **THEN** the trader shows current level 1, next level 2, required player level 15 and standing 0.20 marked unchecked
- **AND** no money-spent entry or standing input is shown

#### Scenario: No standing evidence
- **WHEN** a next level's standing threshold is zero or missing, or scav cooldown settings contain a Fence reputation
- **THEN** the displayed requirement is zero or unknown as applicable and the standing status remains unchecked

#### Scenario: No target
- **WHEN** the trader's level is not known or is already the last listed level
- **THEN** the view shows Unknown or the recorded highest level, respectively, and does not list hypothetical requirements

### Requirement: Progress fits both Quests widths with the real fonts

Progress SHALL fit the available Quests pane with the bundled Geist and Literata fonts at 960 by 720 and 1660 by 870 logical pixels. Labels SHALL wrap rather than overlap, and requirements below the visible pane SHALL remain reachable by vertical scrolling.

#### Scenario: Both real-font widths
- **WHEN** the player opens Progress at each specified size
- **THEN** the view control and the text and requirements in the pane have no horizontal overflow

#### Scenario: Long names or many traders
- **WHEN** a trader name wraps or the trader rows do not fit in the viewport
- **THEN** names and requirements stay separate and the final row is reachable by scrolling

### Requirement: Goal text distinguishes listed quests from unavailable requirements

Kappa SHALL show recorded finishes out of listed quests and its unchecked quest count. It SHALL say that trader loyalty, player level and Collector’s item hand-ins are separate and do not count. Lightkeeper SHALL show its existing quest counts when requirement data is available, and "Requirements unavailable for this mode" instead of any quest counts when it is not.

#### Scenario: Kappa counts recorded finishes only
- **WHEN** a fixture lists four Kappa quests with one log finish, one manual finish, one failure and one without a recorded state
- **THEN** Kappa shows "2 of 4 listed quests finished" and names the three excluded requirements

#### Scenario: Lightkeeper root missing
- **WHEN** the mode’s task catalog has no affirmative Lightkeeper flag and the current wipe has recorded quest finishes
- **THEN** Lightkeeper says "Requirements unavailable for this mode" and shows no zero out of zero or unchecked quest count

### Requirement: The player can record Lightkeeper access in Progress

Progress SHALL offer "I have Lightkeeper access" and show saved values as player-entered, not verified. The checkbox SHALL work without Lightkeeper requirement data when the mode's catalog and current progress are readable. The last manual change SHALL offer Undo and Redo. Access SHALL NOT change quest state or trader loyalty. A failed access write or Undo SHALL show its reason in the goal and keep the previous value shown.

#### Scenario: Set and undo access
- **WHEN** the player checks access with no prior value, then chooses Undo
- **THEN** the checkbox first shows checked and player-entered, then returns to the unset, unchecked state without changing the displayed quest progress
- **AND** Lightkeeper does not appear in the trader loyalty list

#### Scenario: Unchecking is a manual value
- **WHEN** the player unchecks a previously checked access value
- **THEN** it shows unchecked and player-entered, distinct from unset, and Undo restores checked

#### Scenario: No readable current wipe
- **WHEN** the current mode's catalog is shown but its local progress projection is stale, loading or unreadable
- **THEN** the checkbox and Undo and Redo actions are not actionable, and the pane does not show another mode's or wipe's access as current

#### Scenario: Saved but not yet reread
- **WHEN** an access write or Undo has committed and the read started after it has not landed
- **THEN** the checkbox and Undo and Redo remain disabled; the previous value is not offered for another action

#### Scenario: Access write fails
- **WHEN** the store reports a storage failure or busy for an access edit
- **THEN** the Lightkeeper goal shows that reason, no event is recorded and the previously shown access value remains
