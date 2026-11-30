# Spec delta

## MODIFIED Requirements

### Requirement: A pushed release tag starts a publish run
The repository SHALL start its release workflow when a tag whose name starts with `v` is pushed, and SHALL build and gate the tagged commit on a GitHub-hosted Windows runner only if the tag is valid. The workflow SHALL also accept a manual run from `main` that names an existing tag, and SHALL apply the same admission rules as for a pushed tag. No other event SHALL publish a release.

#### Scenario: Tag pushed
- **WHEN** `release:tag` pushes an annotated version tag to `origin`
- **THEN** a release workflow run starts for that tag

#### Scenario: Manual run for an existing tag
- **WHEN** the user starts the release workflow by hand with a valid Targrid tag that exists on `origin` and has no release
- **THEN** the run validates, builds and publishes that tag exactly as a push of the tag would

#### Scenario: Manual run for a missing tag
- **WHEN** the user starts the release workflow by hand with tag `v9.9.9`, which does not exist on `origin`
- **THEN** the run fails before building, naming the tag, and no release is created

#### Scenario: Manual run from another branch
- **WHEN** the user starts the release workflow by hand from branch `feat/x` with a version tag
- **THEN** the run fails before building, saying a manual run must start from `main`, and no release is created

#### Scenario: Branch push or pull request
- **WHEN** a commit is pushed to `main` or to a pull request branch
- **THEN** no release workflow run starts

### Requirement: Only a valid release tag is built
Before building, the run SHALL refuse the tag unless all of these hold: the tag is annotated; its name is `v` followed by strict SemVer with no build metadata; its commit is on `main`'s first-parent line on `origin`; that commit's root `pubspec.yaml` names `targrid` and its version equals the tag's version; its `CHANGELOG.md` has a section headed by the tag name; and its tree has the release tooling the run calls (`package:release`, the tag check and the map pack check). A refusal SHALL name the tag or the failed check.

#### Scenario: Valid final tag
- **WHEN** an annotated tag points at a first-parent `main` commit whose pubspec names `targrid` and matches the tag version and whose changelog contains that version
- **THEN** validation passes and the build starts

#### Scenario: Lightweight tag
- **WHEN** `v0.6.0` is a lightweight tag
- **THEN** the run fails before building with a message that the tag is not annotated, and no release is created

#### Scenario: Not a release version
- **WHEN** the tag is `v0.6` or `v0.6.0+5`
- **THEN** the run fails before building, naming the tag as not a strict SemVer release version, and no release is created

#### Scenario: Commit not on main
- **WHEN** `v0.6.0` points at a commit that is only on a feature branch, or only reached `main` through a merged branch
- **THEN** the run fails before building, saying the commit is not on `main`'s first-parent line, and no release is created

#### Scenario: Pubspec disagrees with the tag
- **WHEN** `v0.6.0` points at a Targrid commit whose pubspec says `0.5.0`
- **THEN** the run fails before building, naming both versions, and no release is created

#### Scenario: No changelog section
- **WHEN** the tagged Targrid commit's `CHANGELOG.md` has no `## v0.6.0` section
- **THEN** the run fails before building, naming the missing section, and no release is created

#### Scenario: Tag predates packaging
- **WHEN** the tagged Targrid checkout lacks a `package:release` task or the tag check
- **THEN** the run fails before building, saying the tag predates release publishing, and no release is created

#### Scenario: Tag predates Targrid
- **WHEN** a manual run from `main` names a pre-rename tag, even if its checkout has all the packaging tasks
- **THEN** release admission fails before any tool from the tag's `mise.toml` is installed, naming the tag and saying it predates Targrid; no release or draft is created, and prior publications are unchanged

### Requirement: The published bundle passed every offline gate
The run SHALL check out the tagged commit with full history and run, in order and stopping at the first failure, the same gates CI runs: static analysis, the fast tests, the map pack check, the Release build with its bundle check, qualification against that build, packaging of that build, and the packaged installer probe. Nothing SHALL be published unless every gate passed.

#### Scenario: All gates pass
- **WHEN** every gate passes for a Targrid tag
- **THEN** the run proceeds to publishing with the zip, the setup and `SHA256SUMS.txt` that packaging wrote

#### Scenario: A gate fails
- **WHEN** the qualification tier fails for a Targrid tag
- **THEN** the run fails at that step, packaging does not run, and no release or draft exists for the tag

#### Scenario: Gates match CI
- **WHEN** the CI workflow's gate steps and the release workflow's gate steps are compared
- **THEN** both come from the same shared definition, so their steps, order and environment are the same

#### Scenario: Installer verification fails
- **WHEN** the installer probe fails on a packaged Targrid build
- **THEN** the run fails before upload and no release or draft is created

### Requirement: A release holds exactly the packaged assets
The published release SHALL have exactly three assets: `Targrid-<version>-windows-x64.zip`, `Targrid-<version>-windows-x64-setup.exe` and `SHA256SUMS.txt`, the files packaging wrote for the tagged commit. Before the release is created, the publishing step SHALL verify `SHA256SUMS.txt` against the digest the build job reported and every file against `SHA256SUMS.txt`, and SHALL refuse a missing, extra or mismatching file.

#### Scenario: Assets published
- **WHEN** a Targrid tag for `<version>` is published
- **THEN** its release lists `Targrid-<version>-windows-x64.zip`, `Targrid-<version>-windows-x64-setup.exe` and `SHA256SUMS.txt`, and each file's SHA-256 matches its line in `SHA256SUMS.txt`

#### Scenario: Asset altered between jobs
- **WHEN** the setup the publishing step receives does not match its line in `SHA256SUMS.txt`
- **THEN** publishing fails naming the file, and no release or draft is created

#### Scenario: Whole set replaced between jobs
- **WHEN** the publishing step receives a zip, a setup and a `SHA256SUMS.txt` that agree with each other, but that `SHA256SUMS.txt` does not match the digest the build job reported
- **THEN** publishing fails naming `SHA256SUMS.txt`, and no release or draft is created

#### Scenario: Asset missing
- **WHEN** the publishing step receives no zip
- **THEN** publishing fails naming the missing file, and no release or draft is created
