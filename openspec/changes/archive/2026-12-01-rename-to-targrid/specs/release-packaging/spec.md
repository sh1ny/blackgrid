# Spec delta

## MODIFIED Requirements

### Requirement: The zip holds exactly the bundle and the notices
Packaging SHALL write `Targrid-<version>-windows-x64.zip`. The zip SHALL hold one top-level folder, `Targrid-<version>/`, containing every file of the bundle at its bundle-relative path plus `THIRD_PARTY_NOTICES.md`, and nothing else.

#### Scenario: Zip contents
- **WHEN** version `0.6.0-beta.1` is packaged
- **THEN** `Targrid-0.6.0-beta.1-windows-x64.zip` lists `Targrid-0.6.0-beta.1/targrid.exe`, every other bundle file under the same folder, and `Targrid-0.6.0-beta.1/THIRD_PARTY_NOTICES.md`, and no other entry

#### Scenario: Notices missing
- **WHEN** `THIRD_PARTY_NOTICES.md` is missing from the repository
- **THEN** packaging exits non-zero, and no zip is left in `build/release/`

### Requirement: The installer installs per user and keeps user data
Packaging SHALL write `Targrid-<version>-windows-x64-setup.exe`. Setup SHALL install Targrid without elevation into `%LOCALAPPDATA%\Programs\Targrid` by default, create a Targrid Start menu shortcut, and create a Targrid desktop shortcut only if selected. Targrid SHALL use one fixed AppId distinct from Blackgrid's. Neither setup nor uninstall SHALL migrate, replace or remove Blackgrid's installation, or delete data from either profile.

Setup SHALL refuse a destination that contains `blackgrid.exe` or is either product's LocalAppData profile directory or one of its descendants. The refusal SHALL name the conflict before Setup changes program files, shortcuts or uninstall entries. The same refusal SHALL apply to an interactive or silent install.

Only a read-only pre-install destination guard is allowed in the script's code. Setup SHALL have no install-delete, uninstall-delete, or uninstall-run entries. Each bundled file entry SHALL use `ignoreversion`.

#### Scenario: Installer settings
- **WHEN** the installer script is compiled for version `0.6.0` with build number `412`
- **THEN** setup requests the lowest privileges, defaults to the per-user Targrid programs folder, uses the committed Targrid application ID, links `targrid.exe` from Targrid shortcuts, and displays versions `0.6.0.412` and `0.6.0` in their respective fields

#### Scenario: Install alongside Blackgrid
- **WHEN** Targrid is installed in a separate location while Blackgrid is already registered
- **THEN** Windows lists separate applications, Targrid shortcuts launch `targrid.exe`, and the prior Blackgrid install directory, shortcuts and uninstall entry are unchanged

#### Scenario: Selected destination contains the old executable
- **WHEN** the user selects or passes a custom directory containing `blackgrid.exe`
- **THEN** Setup refuses the destination and leaves every file in that directory unchanged

#### Scenario: Selected destination is a local profile
- **WHEN** the selected directory is `%LOCALAPPDATA%\Blackgrid`, `%LOCALAPPDATA%\Targrid`, or a child of either
- **THEN** Setup refuses the destination without creating or changing files there

#### Scenario: Installer cannot add a deletion hook
- **WHEN** the installer configuration is checked
- **THEN** no `[InstallDelete]`, `[UninstallDelete]` or `[UninstallRun]` section is accepted, `[Code]` defines only `PrepareToInstall`, and it does not call `DeleteFile`, `DelTree`, `RemoveDir`, `RenameFile`, `FileCopy`, `CreateDir`, `ForceDirectories`, `SaveStringToFile`, `Exec`, `ShellExec`, `RegWrite*` or `RegDelete*`

#### Scenario: Installer code gains a side effect
- **WHEN** the checked script's `[Code]` calls one of the forbidden routines or defines another installer event
- **THEN** the installer script test fails and names the call or event

#### Scenario: User data on uninstall
- **WHEN** the user uninstalls Targrid while either or both product profiles exist
- **THEN** the uninstaller removes only files that Targrid setup installed, leaving both data directories and the Blackgrid installation intact

#### Scenario: Upgrade or downgrade replaces every file
- **WHEN** a version of Targrid is installed over another version of Targrid
- **THEN** the installer uses the same AppId and replaces every bundled file instead of keeping a file whose version number is the same or newer

#### Scenario: Files cannot keep a newer installed version
- **WHEN** the file entries in the installer configuration are checked
- **THEN** each has `ignoreversion`, and the structural check fails if one does not

#### Scenario: Prerelease version in file version
- **WHEN** version `0.6.0-beta.2` with build number `415` is packaged
- **THEN** the displayed version is `0.6.0-beta.2`, and the numeric file version is `0.6.0.415`
