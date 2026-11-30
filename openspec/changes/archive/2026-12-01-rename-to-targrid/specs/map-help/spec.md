# Spec delta

## MODIFIED Requirements

### Requirement: Help explains how the player's position reaches the map
The help SHALL say, in plain language, that the player's position and facing come from screenshots taken with the game's own screenshot key during a raid, which Targrid reads from the screenshot folder set in Settings, and that Targrid never captures the screen for this. It SHALL say that without such a screenshot the map shows no position. It SHALL NOT name a specific key binding, since the key is set in the game.

#### Scenario: Position section content
- **WHEN** the help dialog is open
- **THEN** it shows a position section that mentions the game's screenshot key, the screenshot folder in Settings, and that no screenshot means no position

#### Scenario: No promise of live capture
- **WHEN** the help dialog's text is read
- **THEN** it contains no claim that Targrid captures, records or watches the game screen to find the player
