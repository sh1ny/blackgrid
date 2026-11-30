# Tasks

## Test map

`red` marks a new or changed expectation, not a recorded test run. `green` identifies existing unchanged coverage to rerun. Hosted-only rows must be checked from the PR's Windows job. Do not run local tests, builds or analysis while the owner is gaming. Wait until the gaming check clears, then run the configured `pr.validate`; do not replace or bypass it.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| app-icon → executable and installer icon | Installer script points at the icon | `test/tool/release/installer_script_test.dart` | SetupIconFile resolves to the committed ico and UninstallDisplayIcon is the installed exe | red |
| app-icon → executable and installer icon | Setup icon moved | `test/tool/release/installer_script_test.dart` | a script naming another setup icon or none fails naming the setting | green |
| app-icon → header and startup icon | Header shows the logo | `test/ui/brand_lockup_test.dart` | top bar variant sets a 32x32 logo beside the wordmark and tagline | red |
| app-icon → header and startup icon | Startup screen shows the logo | `test/ui/app_test.dart` | app-icon: Startup screen shows the logo | red |
| app-icon → header and startup icon | Logo is not announced | `test/ui/brand_lockup_test.dart` | the lockup adds only its two texts to the semantics tree | red |
| app-icon → header and startup icon | Vector fails to load | `test/ui/brand_lockup_test.dart` | header keeps the Targrid name when the logo asset fails | red |
| continuous-integration → packaged installer | The packaged installer rejects protected destinations | `tool/ci/verify_installer.ps1` | rejects the legacy executable and both profile paths with exit 7 and no writes | red |
| continuous-integration → packaged installer | An allowed destination installs and uninstalls Targrid | `tool/ci/verify_installer.ps1` | installs, reinstalls, then removes only Targrid's program files | red |
| continuous-integration → packaged installer | Executable properties name Targrid | `tool/ci/verify_installer.ps1` | installed exe carries the four Targrid identity fields | red |
| continuous-integration → packaged installer | Product properties retain the previous identity | `tool/ci/verify_installer.ps1` | verifies each field and reports the mismatching property | red |
| continuous-integration → packaged installer | Invoked outside hosted Windows CI | `tool/ci/verify_installer.ps1` | denies the installer probe without the hosted runner marker before Setup starts | red |
| continuous-integration → packaged installer | The packaged installer does not exercise the guard | `tool/ci/verify_installer.ps1` | requires the exact exit status, guard reason and unchanged destination | red |
| continuous-integration → gate ordering | All gates pass | `test/tool/ci/workflow_test.dart` | gate steps run in order, including installer verification after packaging | red |
| continuous-integration → gate ordering | Analysis fails | `test/tool/ci/workflow_test.dart` | gate steps run in order and have no error override | red |
| continuous-integration → gate ordering | The bundle check fails | `test/tool/ci/workflow_test.dart` | gate steps run in order and have no error override | red |
| continuous-integration → gate ordering | Packaging fails | `test/tool/ci/workflow_test.dart` | gate steps run in order and have no error override | red |
| continuous-integration → gate ordering | The installer probe fails | `test/tool/ci/workflow_test.dart` | upload follows installer verification and does not override failure | red |
| continuous-integration → qualification audit | Only allowlisted tests skip | `test/tool/ci/qualification_audit_test.dart` | allowlisted private-input skips pass and are listed | green |
| continuous-integration → qualification audit | A host-platform skip is covered on CI | `test/qualification/m2_vision_self_check_test.dart` | self-check from bundle copied under Cyrillic path exits 0 | red |
| continuous-integration → qualification audit | An unlisted skip | `test/tool/ci/qualification_audit_test.dart` | an unlisted skip fails naming the file and reason | green |
| continuous-integration → qualification audit | The report is missing or unreadable | `test/tool/ci/qualification_runner_test.dart` | rejects missing or malformed machine output | green |
| continuous-integration → qualification audit | A test fails | `test/tool/ci/qualification_runner_test.dart` | preserves failed test status even when an audit succeeds | green |
| interface-theme → Ember surfaces and labels | A docked panel has no shadow | `test/ui/ember_surfaces_test.dart` | docked panels use panel colour, hairline and no elevation in both rooms | green |
| interface-theme → Ember surfaces and labels | Section labels are sentence case | `test/ui/ember_surfaces_test.dart` | section labels are sentence case | green |
| interface-theme → Ember surfaces and labels | The brand lockup keeps its capitals | `test/ui/brand_lockup_test.dart` | top bar variant sets a 32x32 logo beside the wordmark and tagline | red |
| local-data-durability → Targrid profile | First launch with no local profiles | `test/data/local_paths_test.dart` | a fresh profile opens a Targrid database with defaults | red |
| local-data-durability → Targrid profile | Blackgrid profile exists at first launch | `test/data/local_paths_test.dart` | a legacy-only profile stays untouched and its settings are not loaded | red |
| local-data-durability → Targrid profile | Both profiles exist | `test/data/local_paths_test.dart` | both profiles exist and only Targrid data is reopened | red |
| local-data-durability → Targrid profile | Targrid profile cannot be opened | `test/data/local_paths_test.dart`, `test/ui/app_test.dart` | a blocked Targrid root does not fall back; any other open failure shows the generic storage message | red |
| item-icons → outbound identification | An item icon GET identifies Targrid | `test/data/item_icon_client_test.dart` | sends the Targrid User-Agent, GET, and If-None-Match | red |
| prepared-map-packs → outbound identification | An offline map preparation fetch identifies Targrid | `test/maps/map_preparation_test.dart`, `tool/maps/prepare.dart` | acquisition sends the Targrid User-Agent through `http.runWithClient`; artwork refresh uses the same constant | red |
| local-data-durability → unreadable settings | Damaged settings record at startup | `test/application/settings_load_test.dart` | a settings row that is not JSON loads defaults, sets the notice and keeps the row bytes | green |
| local-data-durability → unreadable settings | Settings written by a newer version | `test/application/settings_load_test.dart` | a settings row naming an unknown mode or map loads defaults and sets the notice | green |
| local-data-durability → unreadable settings | Readable settings show no message | `test/application/settings_load_test.dart` | a readable settings row loads as saved with no notice | green |
| local-data-durability → unreadable settings | Next save replaces the unreadable record | `test/application/settings_load_test.dart` | the first save after a default start clears the notice and reads back after reopening | green |
| local-data-durability → unreadable settings | Replace import clears the message | `test/application/settings_load_test.dart` | a Replace import after a default start clears the settings notice on reload | green |
| local-data-durability → newer database | Newer schema version on disk | `test/ui/app_test.dart`, `test/data/migration_test.dart` | a newer database shows the newer-version startup message; newer schema refuses without downgrade reset deletion or byte mutation | red |
| local-data-durability → newer database | Other open failure | `test/ui/app_test.dart` | any other open failure shows the generic storage message | green |
| map-help → player position | Position section content | `test/ui/map_help_test.dart` | position help names Targrid, Settings and the game screenshot key | red |
| map-help → player position | No promise of live capture | `test/ui/map_help_test.dart` | position help says Targrid does not capture the screen for this | red |
| player-facing-text → Targrid name | Open the app and Settings | `test/ui/settings_page_shell_test.dart`, `windows/runner/main.cpp` | Settings version and Flutter title name Targrid; inspect the native `window.Create` caption at review, since it is outside the widget tree | red |
| player-facing-text → Targrid name | Storage error before the app starts | `test/ui/app_test.dart` | a newer database shows the newer-version startup message | red |
| player-facing-text → Targrid name | Map help without a saved screenshot | `test/ui/map_help_test.dart` | position help names Targrid, Settings and the game screenshot key | red |
| release-bundle-integrity → inventory | Complete bundle passes inventory | `test/tool/vision/check_bundle_test.dart` | inventory passes on synthetic complete bundle | red |
| release-bundle-integrity → inventory | Unexpected DLL | `test/tool/vision/check_bundle_test.dart` | inventory fails naming unexpected dll | green |
| release-bundle-integrity → inventory | Previous executable left in the bundle | `test/tool/vision/check_bundle_test.dart` | inventory fails naming the stale Blackgrid executable | red |
| release-bundle-integrity → inventory | Missing expected file | `test/tool/vision/check_bundle_test.dart` | inventory fails naming missing model | green |
| release-bundle-integrity → inventory | Capture library missing | `test/tool/vision/check_bundle_test.dart` | inventory fails naming missing capture library or binding | green |
| release-bundle-integrity → inventory | Marker template missing | `test/tool/vision/check_bundle_test.dart` | inventory fails naming missing marker template or metadata | green |
| release-bundle-integrity → artwork notice | Marker notice complete | `test/tool/vision/check_bundle_test.dart` | notices accept marker screenshot provenance and the Targrid licence statement | red |
| release-bundle-integrity → artwork notice | Marker notice stale | `test/tool/vision/check_bundle_test.dart` | game artwork notices step fails naming a stale marker sha | green |
| release-bundle-integrity → executable icon | Icon matches | `test/tool/vision/check_bundle_test.dart` | app icon step verifies the ten sizes on targrid.exe | red |
| release-bundle-integrity → executable icon | Stale executable icon | `test/tool/vision/check_bundle_test.dart` | app icon step rejects the Flutter default icon | green |
| release-bundle-integrity → executable icon | No icon resource | `test/tool/vision/check_bundle_test.dart` | app icon step reports a missing or malformed resource | green |
| release-packaging → ZIP contents | Zip contents | `test/tool/release/package_test.dart` | the zip holds the bundle and notices under one versioned folder and nothing else | red |
| release-packaging → ZIP contents | Notices missing | `test/tool/release/package_test.dart` | missing notices fail and leave no zip | green |
| release-packaging → installer and user data | Installer settings | `test/tool/release/installer_script_test.dart`, `test/tool/release/package_test.dart` | requests lowest privileges, the Targrid folder and the committed distinct AppId; ISCC gets the display and file versions | red |
| release-packaging → installer and user data | Install alongside Blackgrid | `tool/ci/verify_installer.ps1` | a separate install retains the old install, registry key and shortcut | red |
| release-packaging → installer and user data | Selected destination contains the old executable | `tool/ci/verify_installer.ps1` | rejects the legacy executable and both profile paths with exit 7 and no writes | red |
| release-packaging → installer and user data | Selected destination is a local profile | `tool/ci/verify_installer.ps1` | rejects the legacy executable and both profile paths with exit 7 and no writes | red |
| release-packaging → installer and user data | Installer cannot add a deletion hook | `test/tool/release/installer_script_test.dart` | the installer has only the read-only destination hook | red |
| release-packaging → installer and user data | Installer code gains a side effect | `test/tool/release/installer_script_test.dart` | adding a deletion call or another event names the violation | red |
| release-packaging → installer and user data | User data on uninstall | `tool/ci/verify_installer.ps1` | installs, reinstalls, then removes only Targrid's program files | red |
| release-packaging → installer and user data | Upgrade or downgrade replaces every file | `tool/ci/verify_installer.ps1` | same AppId reinstall restores modified owned payload | red |
| release-packaging → installer and user data | Files cannot keep a newer installed version | `test/tool/release/installer_script_test.dart` | every files entry carries ignoreversion | green |
| release-packaging → installer and user data | Prerelease version in file version | `test/tool/release/package_test.dart` | a beta version keeps its prerelease in the display version and drops it from the file version | green |
| release-publishing → tag triggers | Tag pushed; branch push or pull request | `test/tool/ci/release_workflow_test.dart` | triggers are tag pushes matching v* and workflow_dispatch with a tag input | green |
| release-publishing → tag triggers | Manual run for an existing tag; missing tag; another branch | `test/tool/ci/release_workflow_scripts_test.dart` | dispatch resolves the tag like a push; refuses missing and off-main dispatch | green |
| release-publishing → valid release tag | Valid final tag; pubspec mismatch; no changelog section; version form; commit not on main | `test/tool/release/verify_tag_test.dart` | final tag writes notes and metadata; invalid inputs fail naming the check | green |
| release-publishing → valid release tag | Lightweight tag | `test/tool/ci/release_workflow_scripts_test.dart` | refuses a lightweight tag | green |
| release-publishing → valid release tag | Tag predates packaging; tag predates Targrid | `test/tool/ci/release_workflow_scripts_test.dart` | the tooling guard rejects incomplete Targrid toolchains and refuses Blackgrid despite complete release tasks | red |
| release-publishing → offline gates | All gates pass; a gate fails; gates match CI | `test/tool/ci/workflow_test.dart`, `test/tool/ci/release_workflow_test.dart` | shared CI gates run in order and have no error override | red |
| release-publishing → offline gates | Installer verification fails | `test/tool/ci/workflow_test.dart` | upload follows installer verification and does not override failure | red |
| release-publishing → packaged assets | Assets published | `test/tool/ci/release_workflow_scripts_test.dart` | publish uploads the Targrid setup, ZIP and sums, then publishes once | red |
| release-publishing → packaged assets | Asset altered between jobs | `test/tool/ci/release_workflow_scripts_test.dart` | publish refuses a file that fails sha256sum before any POST | green |
| release-publishing → packaged assets | Whole set replaced between jobs | `test/tool/ci/release_workflow_scripts_test.dart` | publish refuses sums that differ from the gates digest output | green |
| release-publishing → packaged assets | Asset missing | `test/tool/ci/release_workflow_scripts_test.dart` | publish refuses a missing or extra file before any POST | green |
| scan-frame-recording → session directory | Switching recording on | `test/data/local_paths_test.dart`, `test/data/scan_frame_recorder_test.dart` | recordings resolve under Targrid; start creates the session folder named by local start time | red |
| scan-frame-recording → session directory | Folder name already used | `test/data/scan_frame_recorder_test.dart` | a second start in the same second uses the -2 suffix | green |
| scan-frame-recording → session directory | Folder cannot be created | `test/data/scan_frame_recorder_test.dart` | folder creation failure leaves recording off with the error | green |
| settings-page → replay recovery | Replay recovery guidance | `test/ui/settings_local_progress_test.dart` | interrupted replay keeps the retry date and names Targrid | red |

## 1. Rename Targrid across the app and its Windows release

- [x] 1.1 Record ADR 0054 and its partial supersessions in the architecture index. Generate the new installer UUID once, record it there, and verify it differs from ADR 0025. Land C2 and C4 in the ADR. Confirm the reviewed deltas carry C1, C3 and C5 with `openspec validate rename-to-targrid --strict`.
- [x] 1.2 Write the changed UI and profile expectations before changing production code. Update the existing lockup, startup, settings, replay, import and Map help assertions. Add isolated `LocalPaths` fixtures that open the selected SQLite file, distinguish the two profiles and exercise a blocked Targrid root without a fallback. The named widget, storage and frame-recorder rows run in the offline gate after the gaming check clears and again on hosted CI.
- [x] 1.3 Cut over the unpublished package names and all tracked Dart callers, the progress package directory and tool task paths. Rename the title, wordmark, About/version copy, help and errors. Move app data to the new root and filename; record C6 at `LocalPaths.resolve`. Retain the approved native and data identifiers. Verify with 1.2 and pinned analysis after the gaming check clears. Do not change the version, Drift schema, icon, or screenshots.
- [x] 1.4 Write the changed bundle, packaging and publish expectations first. In the existing installer config test, exercise the allowed read-only guard and detect a mutated forbidden event or call. In the bundle fixture, add a stale `blackgrid.exe` to an otherwise valid bundle. Update the packaging fixture and publish workflow script cases to require the Targrid executable, names and checksums, and exercise the release admission guard. Cover ordinary tests in pre-push validation after the gaming check clears, and qualification-tagged release scripts in hosted CI.
- [x] 1.5 Add the hosted probe and its expected cases before implementing the Setup guard. Fail closed without the Windows hosted-runner marker and use synthetic files and registry state only. Exercise the rejected legacy path and both profiles, a successful sibling install, distinct shortcuts and uninstall entry, PE properties, replacement on reinstall and uninstall preserving the profiles. Use `pwsh` and `Start-Process -Wait -PassThru` for exit status and process-tree completion. Check script syntax before shipping; the workflow follow-up verifies the probe against the compiled installer.
- [x] 1.6 Update the Windows target, title, PE fields, installer path and ID, the read-only Setup guard, bundle inventory, ZIP/setup naming, release workflow and qualification references. Verify that the hosted checks are unconditional for each Targrid build and release upload cannot run past a failed gate. Run offline packaging and workflow tests in pre-push validation after the gaming check clears. Hosted execution evidence belongs to the PR workflow follow-up.
- [x] 1.7 Update current public and developer docs, issue-form copy, notices and changelog heading. Preserve historical sections, art and repository URLs. Explain the fresh profile, separate install, closing Blackgrid, uninstall guidance, retained legacy files and clean rebuild. Verify the proposal Release Notes with `mise run release-notes -- --check openspec/changes/rename-to-targrid/proposal.md` when local verification is permitted, or use the same parser coverage in hosted CI. Do not create a new changelog version section or tag.

## Workflow follow-up

- While the owner is gaming, run only light checks such as formatting, OpenSpec validation, script parsing and read-only review. Before every push, including the initial, fix and archive pushes, wait for the gaming check to clear and require the configured `mise run analyze && mise run test`. No hosted-only probe, native build or qualification run is needed locally.
- Run the independent pre-ship review. Ship and watch the PR as KintsugiBot; review-bot requests after fix pushes use sh1ny. Require a passing hosted Windows job, including the Cyrillic-path self-check, release workflow scripts and compiled installer probe, before archiving or reporting ready. Report any unobserved desktop behavior as unverified.
- Archive on the PR branch after the reviewed head is ready, sync the deltas, push the archive commit, and watch its checks. The owner reserved merge, so stop watch at readiness even though the repository default is `pr.merge: agent`. Do not merge.
- PR feedback round 1: the owner approved the User-Agent change. Set the default icon header to `Targrid/0.1.0`, and test the actual GET, header and `If-None-Match` without an override. Share `Targrid/1 independent offline map preparation` between acquisition and artwork refresh. Test acquisition on a fresh temp root using the existing `http.runWithClient` seam: a fake records the first request, returns a non-200 response and exercises the normal `HttpException`. Assert the request URL, User-Agent and unchanged Accept header, without a network call. Wait for the gaming check before `pr.validate`. Hosted `maps:check` must still reproduce the pack byte for byte.

## Verification

- Local at the reviewed head: analysis reported no issues; 3,834 Flutter tests and 137 progress-package tests passed. The two User-Agent tests failed on the old token before the fix.
- [Hosted Windows CI](https://github.com/sh1ny/blackgrid/actions/runs/46521080387) passed analysis, tests, map-pack reproduction, the Release build and bundle check, qualification, packaging and the compiled installer probe at `c137e174`.
- No live-game or owner desktop check was run.
