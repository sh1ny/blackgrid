# Spec delta

## MODIFIED Requirements

### Requirement: Each recording session gets its own folder
Each switch-on SHALL start a new session folder under `%LOCALAPPDATA%\Targrid\scan-frames\`, named by its local start time (`yyyyMMdd-HHmmss`), with a `-2`, `-3`, … suffix when that name exists.

#### Scenario: Switching recording on
- **WHEN** live scan is `ready` and the user turns recording on at 2026-10-10 14:03:07
- **THEN** recording is on and `%LOCALAPPDATA%\Targrid\scan-frames\20261010-140307\` exists

#### Scenario: Folder name already used
- **WHEN** recording is switched on twice within the same second
- **THEN** the second session writes to the folder with the `-2` suffix and the first folder is unchanged

#### Scenario: Folder cannot be created
- **WHEN** the session folder cannot be created
- **THEN** recording is off, the error is shown, and live scan keeps scanning
