# Spec delta

## ADDED Requirements

### Requirement: Hosted gates check the packaged installer
After packaging and before any release upload, the hosted Windows gates SHALL exercise the packaged installer against isolated destinations and synthetic profiles. The probe SHALL NOT start Setup outside a GitHub-hosted Windows runner, run either application, or inspect an installed user's data.

#### Scenario: The packaged installer rejects protected destinations
- **WHEN** it receives a temporary destination with a fixture `blackgrid.exe` or a destination under either profile reserved on the fresh runner
- **THEN** Setup exits 7 and its log names the conflict; no fixture is changed and no installation files are written there

#### Scenario: An allowed destination installs and uninstalls Targrid
- **WHEN** the packaged installer is run in a separate destination with a synthetic Blackgrid registration and synthetic app-data profiles
- **THEN** it installs `targrid.exe` and a distinct uninstall entry, and reinstalling replaces an altered bundled file
- **AND** once the uninstaller and all its descendants have exited, the probe requires a successful exit and fails naming any remaining installation directory or uninstall file; neither profile nor the old registration changes

#### Scenario: Executable properties name Targrid
- **WHEN** the hosted check reads the installed `targrid.exe` version resource
- **THEN** `FileDescription` and `ProductName` are `Targrid`, `InternalName` is `targrid`, and `OriginalFilename` is `targrid.exe`

#### Scenario: Product properties retain the previous identity
- **WHEN** one of the required executable properties is missing or retains the previous name
- **THEN** the hosted gate fails and names the incorrect field

#### Scenario: Invoked outside hosted Windows CI
- **WHEN** the installer probe is invoked off Windows or `RUNNER_ENVIRONMENT` is not `github-hosted`
- **THEN** it exits non-zero before launching Setup or creating test fixtures

#### Scenario: The packaged installer does not exercise the guard
- **WHEN** it installs into a protected destination or exits without the expected refusal
- **THEN** the hosted gate fails and names the case it attempted

## MODIFIED Requirements

### Requirement: CI runs the gates in order and stops at the first failure
The CI run SHALL run, in this order: static analysis (`mise run analyze`), the fast test suite (`mise run test`), the map pack check (`mise run maps:check`), the Release build with its offline bundle check (`mise run build:release`), the qualification tier against that build, packaging of that build (`mise run package:release`), and the hosted installer probe. A failing step SHALL fail the run, and no later step SHALL run.

#### Scenario: All gates pass
- **WHEN** analysis, the fast tests, the map pack check, the Release build, the bundle check, the qualification tier, packaging and the installer probe all succeed
- **THEN** the run reports success

#### Scenario: Analysis fails
- **WHEN** `mise run analyze` reports an error or warning that fails it
- **THEN** the run fails at the analysis step, and the tests, the map pack check, the build, the qualification tier, packaging and the installer probe do not run

#### Scenario: The bundle check fails
- **WHEN** the Release build finishes but `bundle:check` reports a failing step
- **THEN** the run fails at the build step, and the qualification tier, packaging and the installer probe do not run

#### Scenario: Packaging fails
- **WHEN** the qualification tier passes but `mise run package:release` exits non-zero
- **THEN** the run fails at the packaging step and the installer probe does not run

#### Scenario: The installer probe fails
- **WHEN** packaging passes but the installer probe exits non-zero
- **THEN** the run fails at the installer probe and no release package is uploaded

### Requirement: Qualification skips are audited against a committed allowlist
The CI run SHALL fail when a qualification test is skipped for a reason that a committed allowlist does not list. The allowlist SHALL list only two kinds of skip:
- a test that needs private, uncommitted inputs;
- a host-platform skip: a test that skips because of a host setting that a GitHub-hosted runner cannot provide, such as a UTF-8 system code page. It is allowed only when a qualification test that runs on CI covers the same behaviour, and the entry's `why` names that covering test.

Each entry SHALL name the test file and the skip reason it accepts. A skip caused by a missing environment variable or by the capture guard is never a host-platform skip.

#### Scenario: Only allowlisted tests skip
- **WHEN** the qualification tier finishes and the only skipped tests are the inspection corpus test, the targeted-region replay test, the supplied-panel-image test and the in-process Cyrillic-path vision runtime test (on a non-UTF-8 code page), each with its listed reason
- **THEN** the audit passes and lists each accepted skip in the run log

#### Scenario: A host-platform skip is covered on CI
- **WHEN** the allowlist accepts the in-process Cyrillic-path vision runtime test's non-UTF-8 code page skip
- **THEN** its entry names the vision self-check test that opens the bundle under a Cyrillic path through `targrid.exe`, and that test runs on CI and is not reported as skipped

#### Scenario: An unlisted skip
- **WHEN** a qualification test skips with a reason not on the allowlist, for example because an environment variable was not set
- **THEN** the audit fails the run and names the test and its skip reason

#### Scenario: The report is missing or unreadable
- **WHEN** the qualification run produced no machine-readable report, or the report cannot be parsed
- **THEN** the audit fails the run, and a missing report never counts as zero skips

#### Scenario: A test fails
- **WHEN** any qualification test fails
- **THEN** the run fails, whatever the audit reports
