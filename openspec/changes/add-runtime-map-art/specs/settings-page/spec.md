# Settings page delta

## MODIFIED Requirements

### Requirement: Settings sections and their order
The page SHALL list, in its sidebar and in its scrolling column, the sections General, Live scan, Item and map data, Local progress, Game files, Raid timers, Alerts, Maps and Diagnostics, in that order. Choosing a section in the sidebar SHALL scroll it into view and move keyboard focus to it. Choosing Diagnostics SHALL also expand it.

#### Scenario: Sidebar order
- **WHEN** Settings opens
- **THEN** the sidebar lists the nine sections in the order above, followed by nothing else, and no section is named Tracker progress

#### Scenario: Jump to a section
- **WHEN** the player chooses Raid timers in the sidebar
- **THEN** the Raid timers section title is in view and holds keyboard focus

#### Scenario: Jump to Alerts
- **WHEN** the player chooses Alerts in the sidebar
- **THEN** the Alerts section title is in view and holds keyboard focus

#### Scenario: Jump to Diagnostics
- **WHEN** Diagnostics is collapsed and the player chooses it in the sidebar
- **THEN** Diagnostics is expanded and in view

### Requirement: General, Live scan and Map sections
General SHALL hold the theme choice, the game mode (PvP, PvE, Seasonal) and the app version. Live scan SHALL hold live scan on or off with its state, the scan key with its state, record scan frames with its status, and any live scan, hotkey, recording or timing log error. Maps SHALL hold Save marker filters and keep its existing effect.

#### Scenario: Game mode
- **WHEN** the player chooses PvE in General
- **THEN** the app's mode becomes PvE and the status bar shows PvE

#### Scenario: Scan key refused
- **WHEN** the player picks a scan key that cannot be registered
- **THEN** the Live scan section shows the hotkey error and the key still in force

#### Scenario: Live scan unavailable
- **WHEN** live scan is unavailable
- **THEN** the Live scan section says it is unavailable and why

## ADDED Requirements

### Requirement: Maps shows artwork installation progress

Maps SHALL offer the artwork action separately from Refresh map data and name tarkov.dev and GitHub before the player starts it. It SHALL show each map's installation progress and current availability in words. After failure it SHALL explain what was kept and offer an explicit retry.

#### Scenario: Installation in progress
- **WHEN** a map has finished and the next map is downloading or preparing
- **THEN** Maps names both maps, shows the first is ready, shows the next map's current action, and does not offer a second install while this one runs

#### Scenario: Installation fails with a usable map
- **WHEN** Labyrinth's replacement fails and an earlier local or bundled map is still usable
- **THEN** Maps names Labyrinth and the failure, says that the previous map is still available, and allows a retry
