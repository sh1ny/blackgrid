# release-packaging Specification

## Purpose

Turns a checked Windows Release bundle into the packages a version is distributed as: a zip and a per-user installer, with checksums, built only from a bundle that is known to match the commit being packaged.

## Requirements

### Requirement: A release build records what it built
After the bundle check passes, a release build SHALL write a build stamp outside the bundle directory. The stamp SHALL record the version, the build number and the full commit hash of the built `HEAD`. A failed build or bundle check SHALL leave no stamp, including any stamp from an earlier build.

#### Scenario: Successful build writes a stamp
- **WHEN** `mise run build:release` builds version `0.6.0` at a `HEAD` with 412 commits and the bundle check passes
- **THEN** the stamp records version `0.6.0`, build number `412` and the full hash of that `HEAD`

#### Scenario: A failed bundle check leaves no stamp
- **WHEN** a stamp from an earlier build exists and the next build's bundle check fails
- **THEN** no stamp exists after the build, and the build exits non-zero

### Requirement: Packaging uses only a bundle stamped for the current clean HEAD
Packaging SHALL first clear `build/release/`, then refuse, before producing any output, unless all of these hold: the working tree is clean; the bundle directory and its stamp exist; the stamp's commit equals `HEAD`; and its version equals the `pubspec.yaml` version; and the offline bundle check passes on the bundle again. Each refusal SHALL say which condition failed and SHALL exit non-zero.

#### Scenario: Stamp matches HEAD
- **WHEN** the tree is clean, the stamp names the current `HEAD` and the pubspec version, and the bundle check passes
- **THEN** packaging proceeds to build the zip and the installer

#### Scenario: Bundle changed after the build
- **WHEN** the stamp matches `HEAD` but a bundled DLL was replaced after the build, so the bundle check fails
- **THEN** packaging exits non-zero at the bundle check, and `build/release/` holds no package

#### Scenario: Bundle built from another commit
- **WHEN** the stamp's commit differs from `HEAD`
- **THEN** packaging exits non-zero, naming both commits, and `build/release/` holds no package, including any from an earlier run

#### Scenario: No stamp
- **WHEN** the bundle directory exists but has no stamp
- **THEN** packaging exits non-zero and says to run `mise run build:release` first

#### Scenario: Dirty tree
- **WHEN** the working tree has a modified or untracked file
- **THEN** packaging exits non-zero, listing the files

### Requirement: The installer compiler is pinned and verified
Packaging SHALL obtain the installer compiler only from a committed lock entry that records its version, download URL, byte size and SHA-256. It SHALL refuse a download whose size or hash differs from the lock entry, and it SHALL NOT use an installer compiler found on `PATH` or installed elsewhere on the machine.

#### Scenario: Verified compiler
- **WHEN** the downloaded compiler installer matches the lock entry's size and SHA-256
- **THEN** it is installed into the repository's tool cache and used to build the installer

#### Scenario: Hash mismatch
- **WHEN** the downloaded bytes have a different SHA-256 from the lock entry
- **THEN** packaging exits non-zero, naming the expected and actual hashes, and nothing is installed or packaged

#### Scenario: Compiler on PATH
- **WHEN** an `ISCC.exe` from another install is on `PATH` and the cache is empty
- **THEN** packaging still downloads and verifies the pinned compiler and does not run the one on `PATH`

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

### Requirement: Packaging publishes checksums and leaves no partial set
Packaging SHALL write `SHA256SUMS.txt` with one `<sha256>  <file name>` line for the zip and one for the installer. If any stage fails, packaging SHALL remove what it wrote, so `build/release/` never holds a partial set, and SHALL exit 1, naming the failed stage and that stage's own exit code.

#### Scenario: Checksums match
- **WHEN** packaging succeeds
- **THEN** `build/release/` holds exactly the zip, the installer and `SHA256SUMS.txt`, and each listed hash equals the SHA-256 of that file

#### Scenario: Installer compile fails
- **WHEN** the installer compiler exits non-zero after the zip was written
- **THEN** packaging exits 1, names the installer stage and the compiler's exit code, and `build/release/` holds no zip, installer or checksum file
