# Spec delta

## ADDED Requirements

### Requirement: Targrid has its own local data

Targrid SHALL use `%LOCALAPPDATA%\Targrid\targrid.sqlite` for its database and the same product directory for caches, scan logs and frame recordings. It SHALL NOT read, copy, move or delete the previous product's `%LOCALAPPDATA%\Blackgrid` profile or use it as a fallback.

#### Scenario: First launch with no local profiles
- **WHEN** Targrid first starts and there is no Targrid or Blackgrid profile
- **THEN** it creates `%LOCALAPPDATA%\Targrid\targrid.sqlite` with no saved settings, pins, or history from an earlier app session

#### Scenario: Blackgrid profile exists at first launch
- **WHEN** a Blackgrid profile holds saved settings, progress, pins, history and diagnostic files and no Targrid profile exists
- **THEN** Targrid starts with defaults and no records from Blackgrid, creates its own database, and leaves the Blackgrid directory and its contents untouched

#### Scenario: Both profiles exist
- **WHEN** the two profiles exist and the Targrid database has saved settings and history
- **THEN** Targrid reads its own data and leaves the Blackgrid profile untouched

#### Scenario: Targrid profile cannot be opened
- **WHEN** Targrid cannot create or open its profile and a Blackgrid profile is present
- **THEN** Targrid shows the local-storage error and does not open or modify the Blackgrid profile

## MODIFIED Requirements

### Requirement: Unreadable settings start the session with defaults
When the stored settings record cannot be read, because it is damaged or was written by a newer Targrid version, the app SHALL start with default settings and show "Your saved settings could not be read. Default settings are in use until you change one." Loading SHALL NOT rewrite the stored record. The next successful settings save SHALL replace it.

#### Scenario: Damaged settings record at startup
- **WHEN** the stored settings record is not valid JSON and the app starts
- **THEN** the app finishes starting with default settings, the message is shown, and the stored record's bytes are unchanged

#### Scenario: Settings written by a newer version
- **WHEN** the stored settings record names a mode or map this version does not know and the app starts
- **THEN** the app finishes starting with default settings and the message is shown

#### Scenario: Readable settings show no message
- **WHEN** the stored settings record is valid and the app starts
- **THEN** the saved settings are in use and no settings message is shown

#### Scenario: Next save replaces the unreadable record
- **WHEN** the app started with defaults after an unreadable settings record, and the user changes one setting
- **THEN** the save succeeds, the message is cleared, and after a restart the changed settings read back

#### Scenario: Replace import clears the message
- **WHEN** the app started with defaults after an unreadable settings record, and an import of a settings file with "Replace" chosen succeeds
- **THEN** the imported settings are in use and the settings message is cleared

### Requirement: A database from a newer version is refused with its own message
When the stored database was written by a newer Targrid version, the startup screen SHALL show "Your data was saved by a newer version of Targrid. Install that version or a later one to open it. Your data has not been changed." The database file SHALL NOT be downgraded, reset, deleted or modified. Other storage failures SHALL keep the existing generic message.

#### Scenario: Newer schema version on disk
- **WHEN** the database file's schema version is higher than this build's and the app starts
- **THEN** the startup screen shows the newer-version message and the file's bytes are unchanged

#### Scenario: Other open failure
- **WHEN** opening local storage fails for any other reason
- **THEN** the startup screen shows "Local storage or current-user protection could not be opened. Existing data is not reset, downgraded or deleted."
