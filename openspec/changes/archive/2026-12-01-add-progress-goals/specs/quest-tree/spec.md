# Quests area delta

## MODIFIED Requirements

### Requirement: Inspector shows the selected quest
With Quests shown, the inspector SHALL show the selected quest's name, trader, Kappa and Lightkeeper tags, state with source and controls, unlock path, the quests it unlocks with the status each needs, and its start and finish item rewards. An unknown flag SHALL read "not checked" with a dashed tag. With no selection and no reward filter it SHALL say "No quest selected". Goal counts and trader loyalty SHALL appear in the Progress pane, not in the inspector or the Tree pane.

#### Scenario: Full details
- **WHEN** Gunsmith Part 13 is selected
- **THEN** the inspector lists 12 quests before it in unlock order, each with its recorded state and "needed finished", what it unlocks, and its rewards by phase

#### Scenario: Unknown flags and rewards
- **GIVEN** a quest with an unknown Kappa flag and unknown finish rewards
- **WHEN** it is selected
- **THEN** the Kappa tag reads "Kappa: not checked" with a dashed border, and the finish rewards read "Finish rewards are not known"

#### Scenario: Reward item missing from item data
- **GIVEN** a reward item ID with no entry in the item catalog
- **WHEN** the rewards are listed
- **THEN** the row reads "Item not in item data" instead of a name

#### Scenario: Prerequisite needing a status other than finished
- **WHEN** an unlock edge accepts only active or failed
- **THEN** its edge is dashed, and the inspector row says "needs it active" or "needs it failed"

## ADDED Requirements

### Requirement: Quests has a read-only Progress view

Quests SHALL open on Tree by default and offer Progress next to it. Progress SHALL show finished, required and unchecked goal counts, followed by trader loyalty for the effective mode. Switching views SHALL preserve the tree's trader, selection, reward filter and scroll position. Progress SHALL NOT show Tree's toolbar or add controls that change progress.

#### Scenario: Switch views and return
- **GIVEN** a quest is selected in Tree and its canvas is scrolled
- **WHEN** the player opens Progress and then returns to Tree
- **THEN** Progress displays the Kappa, Lightkeeper and loyalty sections, and Tree returns to the same selection and scroll position

#### Scenario: Missing catalog
- **WHEN** Progress has no catalog for the effective mode
- **THEN** it says why rather than showing counts or trader levels for another mode

#### Scenario: Unreadable progress with catalog data
- **WHEN** Progress has the effective mode's catalog but its progress read fails
- **THEN** the catalog counts are still visible but finished counts and current loyalty are unknown, with a reason explaining that progress could not be read

#### Scenario: The graph cannot be drawn
- **WHEN** a prerequisite cycle makes Tree unavailable but the current mode's catalog and progress are present
- **THEN** Progress still shows the goal counts and trader rows drawn from those inputs

#### Scenario: Graph error and unreadable progress
- **WHEN** a prerequisite cycle makes Tree unavailable and the current mode's progress read has failed
- **THEN** Progress shows the catalog required and unchecked counts, unknown finished counts and current loyalty, and the progress-unavailable reason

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
