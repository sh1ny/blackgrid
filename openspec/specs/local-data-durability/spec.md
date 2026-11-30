# local-data-durability Specification

## Purpose
Defines how stored settings, custom pins and item history load at startup, survive a restart, and degrade when a stored record or the database itself cannot be read, so that a bad record never costs the user the rest of their data or the app.

## Requirements

### Requirement: Settings, pins and history survive a restart
Settings, custom pins and item history that were saved SHALL be read back unchanged after the app closes its database and opens it again. A pin the user removed SHALL stay removed after the restart.

#### Scenario: Saved records reopen unchanged
- **WHEN** the user saves non-default settings, adds two pins on different maps and records two history entries, and the database is closed and reopened
- **THEN** the settings, both pins and both history entries read back equal to what was saved

#### Scenario: Removed pin stays removed
- **WHEN** the user adds two pins, removes one, and the database is closed and reopened
- **THEN** only the pin that was not removed reads back

#### Scenario: Failed save is not visible after restart
- **WHEN** saving new settings fails, and the database is closed and reopened
- **THEN** the settings read back are the ones saved before the failed save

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

### Requirement: Unreadable pins are skipped, not fatal
When some stored pin records cannot be read, the app SHALL start, show every readable pin, and show "N saved pins could not be read and are not shown." (with N the count, "1 saved pin" for one). Loading SHALL NOT delete or rewrite the unreadable records.

#### Scenario: One damaged pin among readable ones
- **WHEN** three pins are stored, one of them not valid JSON, and the app starts
- **THEN** the two readable pins are shown, the message says "1 saved pin could not be read and is not shown.", and all three records are still stored

#### Scenario: All pins readable
- **WHEN** every stored pin is readable and the app starts
- **THEN** every pin is shown and no pin message is shown

### Requirement: Unreadable history entries are skipped, not fatal
When some stored history entries cannot be read, the history panel SHALL show every readable entry and the message "N history entries could not be read and are not shown." ("1 history entry … is not shown" for one). Loading SHALL NOT delete or rewrite the unreadable entries.

#### Scenario: One entry with an unknown mode
- **WHEN** three history entries are stored, one naming a mode this version does not know, and history loads
- **THEN** the two readable entries are listed and the message says "1 history entry could not be read and is not shown."

#### Scenario: All entries readable
- **WHEN** every stored history entry is readable and history loads
- **THEN** every entry is listed and no history message is shown

### Requirement: History errors stay visible while entries are listed
The history panel SHALL show its current error message whether or not it lists entries.

#### Scenario: Recording fails while entries are listed
- **WHEN** the history panel lists entries and recording an accepted scan fails
- **THEN** the panel still lists the entries and shows "The accepted scan was not recorded in history."

#### Scenario: Empty history with no error
- **WHEN** no history entries are stored and none failed to load
- **THEN** the panel shows "No items yet." and no error

### Requirement: A database from a newer version is refused with its own message
When the stored database was written by a newer Targrid version, the startup screen SHALL show "Your data was saved by a newer version of Targrid. Install that version or a later one to open it. Your data has not been changed." The database file SHALL NOT be downgraded, reset, deleted or modified. Other storage failures SHALL keep the existing generic message.

#### Scenario: Newer schema version on disk
- **WHEN** the database file's schema version is higher than this build's and the app starts
- **THEN** the startup screen shows the newer-version message and the file's bytes are unchanged

#### Scenario: Other open failure
- **WHEN** opening local storage fails for any other reason
- **THEN** the startup screen shows "Local storage or current-user protection could not be opened. Existing data is not reset, downgraded or deleted."

### Requirement: History retains the recorded verdict
Each newly recorded manual, accepted-scan or correction activity SHALL store the verdict displayed at recording time, when available, atomically with its existing identity, mode, source, time and revision. Re-observing the same item and mode SHALL replace the activity as today. FIR edits, refresh, age ticks and viewing history SHALL NOT rewrite its recorded verdict.

#### Scenario: Each source records its verdict
- **WHEN** a manual selection, accepted scan or correction records an activity with a known displayed verdict
- **THEN** the activity reads back with that verdict and its matching item, mode, source, time and revision

#### Scenario: Later data changes
- **WHEN** the current advice changes after a recorded activity, including through a FIR edit or refresh
- **THEN** the activity's recorded verdict stays unchanged until that item and mode is explicitly recorded again

#### Scenario: No available decision or failed write
- **WHEN** an activity has no displayed decision, or its database write fails
- **THEN** the successful activity has no recorded verdict, or the previous stored row is unchanged and the existing recording error is visible, respectively

### Requirement: Missing history verdicts remain readable
Upgrade SHALL preserve existing activity without inventing verdicts. Missing or unrecognised optional verdict values SHALL load as unknown without losing an otherwise readable row. Old imports SHALL remain supported; a history import carrying a supported recorded verdict SHALL retain it under existing merge and replace rules.

#### Scenario: Upgrade and reopen
- **WHEN** a pre-change database with settings, pins and activity is upgraded and reopened
- **THEN** all existing user records are retained and its legacy activities have unknown recorded verdicts

#### Scenario: Import and round trip
- **WHEN** valid history entries with and without verdicts are imported, saved and reopened
- **THEN** known verdicts are retained, missing verdicts stay unknown, and existing import precedence rules are unchanged

#### Scenario: Unrecognised optional value
- **WHEN** an otherwise readable activity has an unrecognised verdict value
- **THEN** the row remains readable with an unknown indicator and loading does not rewrite its stored bytes

### Requirement: Saved progress-site tokens are deleted at startup
At each launch, the app SHALL delete the saved progress-site token files `pvp.dpapi`, `pve.dpapi` and `seasonal.dpapi`, and the app's own temporary token files `<mode>.dpapi.*.tmp` for those modes, in the local data folder's `credentials` folder, and then that folder when it is empty, without reading, decrypting or sending the files. A failed delete SHALL NOT block startup and SHALL be retried at the next launch. Nothing else in the local data folder SHALL be deleted.

#### Scenario: Upgrade with saved tokens
- **WHEN** the app starts with `credentials\pvp.dpapi` and `credentials\pve.dpapi` in its local data folder
- **THEN** both files and the `credentials` folder are gone, and the database, logs and item icons are unchanged

#### Scenario: Temporary token file left by a crash
- **WHEN** the app starts with `credentials\pvp.dpapi.4242.1700000000.tmp` and no other file in `credentials`
- **THEN** the temporary file and the `credentials` folder are gone

#### Scenario: Nothing saved
- **WHEN** the app starts with no `credentials` folder
- **THEN** startup completes and no folder is created

#### Scenario: A file cannot be deleted
- **WHEN** `credentials\pvp.dpapi` is locked by another process at startup
- **THEN** startup completes, the file is still there, and the next launch deletes it once it is unlocked

#### Scenario: Unexpected file in the folder
- **WHEN** the `credentials` folder also holds a file the user put there
- **THEN** the token files are deleted, the user's file and the folder are kept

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
