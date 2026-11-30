# Spec delta

## ADDED Requirements

### Requirement: Item icon requests identify Targrid
Item icon GET requests from the app SHALL use `Targrid/0.1.0` as their `User-Agent`. The product token changes without changing the icon URL, conditional request headers or cache behavior.

#### Scenario: An item icon GET identifies Targrid
- **WHEN** the installed app requests an item icon from tarkov.dev
- **THEN** the request carries `User-Agent: Targrid/0.1.0`
