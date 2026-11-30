# Spec delta

## ADDED Requirements

### Requirement: Current product text uses the Targrid name

The Windows window title, the app's on-screen titles, Settings, About, help and messages SHALL call the product Targrid. The capitalized wordmark SHALL read `TARGRID`. An instruction that distinguishes the previous product or its files MAY name Blackgrid.

#### Scenario: Open the app and Settings
- **WHEN** the user opens the app and views the version in Settings
- **THEN** the Windows title and version explanation say Targrid and the header wordmark says `TARGRID`

#### Scenario: Storage error before the app starts
- **WHEN** the app cannot open local storage because the database has a newer schema
- **THEN** the startup wordmark and message name Targrid, and the old product name does not appear in the message

#### Scenario: Map help without a saved screenshot
- **WHEN** Map help explains why there is no player position without a saved screenshot
- **THEN** it names Targrid as the app reading the screenshot folder and does not tell the user to open or configure Blackgrid
