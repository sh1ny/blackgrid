# Quest tree delta

## RENAMED Requirements

- FROM: `### Requirement: Quests has a read-only Progress view`
- TO: `### Requirement: Quests has a Progress view`

## MODIFIED Requirements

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

## ADDED Requirements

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
