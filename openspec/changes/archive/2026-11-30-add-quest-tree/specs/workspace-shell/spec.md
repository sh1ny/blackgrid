## MODIFIED Requirements

### Requirement: Selection semantics survive the new layout
The strip and the Scanner's main column SHALL reflect the same current inspection. Existing manual selection, scan correction, history inspection, close-history and return-to-latest-scan actions SHALL remain available. Found in raid SHALL retain existing per-item reset, history and authority rules.

#### Scenario: Selection changes across areas
- **WHEN** an item is selected by search and the user switches between Map, Scanner and Quests
- **THEN** every area shows the same inspection and Found in raid value in the answer strip

#### Scenario: History and later rejected scan
- **WHEN** history is inspected or a later scan is rejected after an accepted scan
- **THEN** existing history isolation and accepted-item retention still apply, with no rejected candidate presented as an accepted answer

### Requirement: Answer precedes the workspace
Map, Scanner and Quests SHALL show the current item picture and name, verdict plate, full reason, per-item Found in raid and a price block directly below the top bar, before workspace or configuration content. Found in raid SHALL be one segmented control (Unknown, Yes, No) with a "Found in raid" label, beside the verdict plate, with the reason below both. Under the item name, a provenance line SHALL say where the shown item came from and, where known, its relative age: "Accepted scan · 12 s ago" (or "Accepted scan · just now"), "Corrected from a scan · 3 min ago · chosen by hand", "Chosen by hand" for a manual selection, and "Current advice · saved 3 min ago" for a history inspection, followed by " in PvE" when the saved mode differs from the current one. The line SHALL use the history rows' relative-age wording, move on with the same periodic age update, and never show a scan number. The price block SHALL show the Flea price with its per-slot price, the best trader's price and name, and the freshness tag, as aligned label and value rows. The strip SHALL use DESIGN.md X10 in both rooms and in every area and grow to fit wrapped content or text scaling. Missing prices SHALL be labelled honestly. Empty and ordinary single-line selected content SHALL share one normal height of at most 100 logical pixels. Raw item IDs SHALL NOT appear below item names.

#### Scenario: Answer first in both areas
- **WHEN** Map, Scanner and Quests are each shown at 1660 by 870 and 960 by 720 logical pixels
- **THEN** the strip is visible without scrolling directly below the top bar and above the workspace, with no configuration panel above it

#### Scenario: Missing item and long reason
- **WHEN** no item is selected, or an item's reason is too long for one line
- **THEN** the strip shows an explicit empty state without a verdict, or wraps the complete reason without overflow respectively

#### Scenario: Price and stable normal height
- **WHEN** an ordinary single-line item is selected, including a Check / May Need item with available prices
- **THEN** price and freshness are visible in the strip, and its height equals the empty state's and is at most 100 logical pixels; missing prices are explicit and long reasons or enlarged text can grow without truncation

#### Scenario: Found in raid sits beside the verdict
- **WHEN** the strip shows a selected item at 1660 by 870 logical pixels
- **THEN** the Found in raid control starts within 24 logical pixels of the verdict plate's right edge, their vertical centres are within 4 logical pixels, and the reason's top is below both

#### Scenario: Provenance line
- **GIVEN** the current mode is PvP
- **WHEN** the strip shows a scan accepted 12 seconds ago, then an item corrected by hand 3 minutes ago, then a history row saved in PvE 3 minutes ago
- **THEN** the provenance line reads "Accepted scan · 12 s ago", then "Corrected from a scan · 3 min ago · chosen by hand", then "Current advice · saved 3 min ago in PvE"

#### Scenario: Provenance age moves on
- **GIVEN** the strip shows a scan accepted just now and nothing else changes
- **WHEN** the clock passes 3 minutes and the periodic age update runs
- **THEN** the provenance line reads "Accepted scan · 3 min ago"

#### Scenario: Price block with both prices
- **GIVEN** an item with a Flea price of 21800, 2 slots, and Therapist at 9400
- **WHEN** the strip is shown at 1660 by 870 logical pixels
- **THEN** the price block at the strip's right end reads Flea "₽21800" with "₽10900 / slot", Trader "₽9400" with "Therapist", and the freshness tag

#### Scenario: Long reason with Found in raid at 1300px
- **GIVEN** a Check / May Need item whose reason is 120 characters long
- **WHEN** the strip is shown at 1300 by 870 logical pixels
- **THEN** the plate, the Found in raid control and the price block are fully visible with no overflow, the Found in raid control either follows the plate on its line or wraps directly under it, and the reason wraps without truncation

#### Scenario: Price block without a Flea price
- **GIVEN** an item that cannot be sold on the Flea and has no trader cash offer
- **WHEN** the strip is shown
- **THEN** the Flea row reads "Can't be sold on the Flea", the Trader row reads "Price unavailable", and no freshness tag is shown


### Requirement: Top bar keeps navigation and timers reachable
The top bar SHALL contain, from left to right, the brand, the Map/Scanner/Quests switch as one segmented control, item search with Ctrl K, enabled raid timers, the inspector toggle, and Stats, Import and Settings as quiet buttons, Settings last. On a wide window the search field SHALL be no wider than 480 logical pixels, and the width it does not use SHALL lie between the search field and the timers, so Settings ends at the top bar's right edge at every wide window width. It SHALL follow DESIGN.md X11: narrow layouts use the hex logo and icon actions with accessible labels and tooltips. Timer visibility and calculations SHALL use existing settings and rules.

#### Scenario: Wide navigation
- **WHEN** the wide shell is shown with all timers enabled
- **THEN** all three timers and labelled Settings, Stats and Import actions are in the top bar

#### Scenario: Narrow navigation and disabled timers
- **WHEN** the window is 960px wide and timer settings hide one timer
- **THEN** the remaining timers and all actions remain reachable without horizontal page scrolling, hidden timers are absent, and icon actions retain names and tooltips

#### Scenario: Anchored search results and explicit selection
- **WHEN** the user types in top search, navigates results by keyboard and dismisses or confirms a result
- **THEN** a height-bounded lazy list of at most 50 options appears at the field in every area, more matches show a refine-search hint, typing or dismissal creates no selection or history, arrows change the active displayed result, Escape dismisses results and confirmation selects and records only the chosen item

#### Scenario: Wide tools alignment
- **WHEN** the wide top bar is shown with enabled timers
- **THEN** search is at most 480 logical pixels wide, timers and tools align at the right edge, the actions read Stats, Import, Settings from left to right as quiet buttons with no outline and timer entries have hairline separators; compact and enlarged-text layouts retain reachable actions without horizontal overflow

#### Scenario: Tools reach the right edge on a very wide window
- **WHEN** the wide top bar is shown at 1920, 2560 and 3440 logical pixels wide, with all timers enabled and with every timer hidden
- **THEN** in each case the search field is at most 480 logical pixels wide, it starts right after the area switch, and the gap between Settings' right edge and the top bar's right edge is the same as at 1660 logical pixels wide, at most 16 logical pixels

#### Scenario: Segmented area switch
- **WHEN** the user selects Map, then Scanner, then Quests, in the top bar's segmented control
- **THEN** the selected segment is marked selected for assistive technology, the others are not, and the area shown changes each time

#### Scenario: Three segments at 960 pixels
- **WHEN** the window is 960 by 720 logical pixels with the compact top bar
- **THEN** Map, Scanner and Quests each show their icon and label, and every timer and action is still reachable without horizontal overflow

#### Scenario: Areas stay mounted
- **GIVEN** Woods is shown on Map and Mechanic's Gunsmith Part 13 is selected in Quests
- **WHEN** the user switches Map, Quests, Scanner, Quests
- **THEN** Woods, the map viewport, the selected quest and the graph's scroll position are as they were left

### Requirement: Inspector preserves the workspace
On Scanner the inspector SHALL provide Recent items, which scrolls, and a Live scan note pinned below it, and no item details, requirements or data-sources panel; those details live in the Scanner's main column. On Map it SHALL provide This raid, Markers, Pins and Quests, and no item details. On Quests it SHALL provide the selected quest's details or the reward filter's matches, as specified by the quest-tree capability. It SHALL start open above 1080px and closed otherwise, initialized once per shell session; later resizing SHALL preserve the user's open/closed state. At widths at most 1080px it SHALL float with a scrim. Closing or resizing SHALL retain the mounted workspace and return focus to the opener. Panel motion SHALL follow DESIGN.md and reduced-motion settings.

#### Scenario: Docked details
- **WHEN** the inspector is opened in a wide window on Scanner
- **THEN** it shows Recent items and the Live scan note beside the main column, and no Inspection details, Requirements or Sources panel

#### Scenario: Resize with open details
- **WHEN** an open inspector crosses the 1080px threshold and is then closed with Escape
- **THEN** it becomes an overlay, preserves selection and the optional-uses expansion state, and returns focus to the opener without resetting the map viewport

#### Scenario: Scanner history leads the inspector
- **WHEN** Scanner's inspector opens with recent items
- **THEN** Recent items is the first section, its rows size to their content with none cut off by a fixed-height box, and history retains lazy image leases

#### Scenario: Initial inspector state follows window width
- **WHEN** a new shell opens above 1080px or at or below 1080px
- **THEN** its inspector starts open or closed respectively, and a subsequent user toggle followed by resizing preserves the user's current state

#### Scenario: Map inspector holds working lists
- **WHEN** Map's inspector opens with an item selected
- **THEN** it shows This raid, Markers, Pins and Quests in that order, and no requirements, sources or history panel

#### Scenario: Quests without quest data
- **WHEN** Map's inspector opens while the effective mode has no task catalog
- **THEN** it still shows the Quests section, holding the reason, after Pins


#### Scenario: Quests inspector follows the selection
- **WHEN** the inspector is open on Quests and the user selects a quest, then clears the selection
- **THEN** it shows that quest's details, then "No quest selected", and never Recent items or Map's lists
