# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The Windows runner opens the Flutter app. Build, bundle check, packaging, and publishing consume the executable in order (`windows/runner/main.cpp:16-32`, `tool/release/src/build_step.dart:50-87`, `tool/release/src/package_step.dart:60-115`, `.github/workflows/release.yml:122-166`). |
| T2 State | Yes | The data root selects a database and caches; Setup's AppId identifies a Windows uninstall entry (`lib/data/local_paths.dart:11-38`, `windows/installer/blackgrid.iss:32-49`). |
| T3 Concurrency | No | No worker, timer, retry, or scheduling change. Startup's existing asynchronous work uses the chosen root (`lib/application/app_services.dart:315-329`). |
| T4 Boundaries | Yes | The change renames package imports, the executable, the installer identity, and release filenames (`pubspec.yaml:1-14`, `windows/CMakeLists.txt:6-10`, `windows/installer/blackgrid.iss:32-49`, `tool/release/src/package_step.dart:82-111`). |
| T5 Volume | No | No new data scan or migration. Setup checks one destination; the bundle check already lists the built files (`tool/vision/check_bundle.dart:175-197`). |
| T6 Risk | Yes | A separate AppId does not prevent two installed products from targeting one folder. Their common libraries could then be overwritten or removed (`windows/installer/blackgrid.iss:32-49,62-68`). |

TIER: FULL

## Context

The product scope and owner decisions are in `proposal.md`. Current code separates the following names:

| Name or identifier | Today | This change |
|---|---|---|
| Native and Flutter titles, header, and Settings version | `windows/runner/main.cpp:30`, `lib/ui/app.dart:42,98,131`, `lib/ui/brand_lockup.dart:27`, `lib/ui/settings/settings_page.dart:409,610` | Use Targrid, with `TARGRID` for the wordmark. Keep the icon, tagline and layout. |
| Help and error messages | `lib/ui/import_dialog.dart:108-109,134`, `lib/ui/map_workspace.dart:33-35`, `lib/ui/settings/local_progress_settings.dart:125`, `lib/ui/settings/screenshot_cleanup_settings.dart:44,77`, `lib/application/task_log_progress_controller.dart:640,817`, `lib/data/local_paths.dart:30` | Replace the previous name in current prompts and fallback messages. Exercise the normal and storage-error app frames and Map help with the existing widget tests. |
| Windows executable, CMake project, and PE product fields | `windows/CMakeLists.txt:6-10`, `windows/runner/Runner.rc:93-98` | Build `targrid.exe`. Use Targrid for the description and product name and `targrid` for the internal name. The runner manifest declares Windows compatibility and other platform settings, not an app bundle ID (`windows/runner/runner.exe.manifest:1-16`); Setup owns the install identity. |
| Installer identity and install path | `windows/installer/blackgrid.iss:32-71` uses `{3DBFACF4-DBDB-4BC3-A5CA-2EC50C0BB82E}`, `{autopf}\Blackgrid`, and Blackgrid shortcuts. Inno uses [AppId](https://jrsoftware.org/inno-setup/documentation/topic_setup_appid.htm) to select the uninstall registry key and identifies a [previous destination](https://jrsoftware.org/inno-setup/documentation/topic_setup_defaultdirname.htm) for the same application. | Generate and commit a distinct UUID once. Install per user under `{autopf}\Targrid` by default. Use Targrid display fields, Start menu shortcut, optional desktop shortcut and launch entry. Retain the new UUID across Targrid versions. No product-specific application registry key changes other than Setup's new uninstall identity. |
| Local data files | `lib/data/local_paths.dart:11-42` selects `%LOCALAPPDATA%\Blackgrid\blackgrid.sqlite`, `logs`, `scan-frames` and `item-icons`; `lib/application/app_services.dart:315-329` routes startup through that object and starts token cleanup. | Use `%LOCALAPPDATA%\Targrid\targrid.sqlite` and its SQLite sidecars. Preserve subdirectory names below the new root. Do not open the old root, including for retired credentials. Keep the database schema, JSON keys, legacy import fingerprint domain (`lib/data/legacy_import.dart:96-113`), and game log and screenshot paths unchanged. |
| Dart workspace packages | `pubspec.yaml:1-14`, `packages/blackgrid_progress/pubspec.yaml:1`, `mise.toml:12,27` | Rename to `targrid` and `targrid_progress`, including the workspace directory, library entry point and package references across source, tests and tools. Regenerate local package resolution. No alias package or dependency version changes. Internal Dart class names, including the generated Drift database type and Ember types, do not change. |
| Runner IPC, native libraries, and technical keys | `windows/runner/local_data_channel.cpp:9,28-39`, `windows/runner/audio_channel.cpp:34`, `windows/runner/recycle_channel.cpp:35`, `tool/vision/bundle_inventory.json:11-15`, `lib/application/app_version.dart:2-5`, `.github/workflows/gates.yml:39-43,92-100`, `windows/runner/win32_window.cpp:19`, `docs/adr/0025-release-packaging.md:21-22` | Retain `blackgrid/local_data`, `blackgrid/audio`, `blackgrid/recycle`, native DLL and ABI names, the Flutter template window class, version define, environment variables, tool caches and build stamp path. Retain hashed assets, calibration URIs and provenance. |
| HTTP client identification | `lib/data/item_icon_client.dart:94-103,132-139`, `tool/maps/pack.dart:783`, `tool/maps/prepare.dart:321` | Replace only the product token in the outbound User-Agent with Targrid for icon downloads and offline map acquisition and artwork refresh. Keep the existing versions, purpose text, request behavior and source provenance. |
| Distribution | `tool/release/src/package_step.dart:82-115`, `.github/workflows/release.yml:122,166`, `tool/vision/check_bundle.dart:33,175-197` | Use Targrid names for the setup script, ZIP, ZIP root, setup executable and publish verification. Keep `SHA256SUMS.txt`, numeric version rules and published releases. The release workflow refuses pre-rename tags. |
| Public docs and images | `README.md:1-13,80,155,228-229`, `PRODUCT.md:55-66`, `windows/runner/resources/app_icon/app_icon.svg:1-6` | Update present-tense names, paths, current release title and install instructions. Leave old notes and ADRs, quoted provenance, both README images, and historical design images unchanged. Label the README images as previous-brand captures. Leave the `sh1ny/blackgrid` URLs, release badge and `origin` for the owner's separate repo rename. |

## Decisions

### D1: Separate installation and storage identities

- **Choice:** Give Targrid its own fixed installer UUID, default install directory, executable and local data directory. Resolve only the Targrid root at startup, before opening storage or cleaning up retired tokens. Do not change the database schema for this rename.
- **Rejected:** Keep the AppId and upgrade Blackgrid in place, or copy/open the previous profile on first launch. Either would couple two products the owner chose to separate.
- **Reversal cost:** High. Both app identities and data directories can exist on the same machine after release.
- **Important:** Yes. It changes install and data behavior.
- **Chosen by:** User.

### D2: Refuse conflicting install locations before any installation writes

- **Choice:** Keep custom destinations. Check the final wizard directory in Inno's [`PrepareToInstall`](https://jrsoftware.org/inno-setup/documentation/topic_scriptevents.htm) event, including silent `/DIR`. Normalize the absolute path. Compare both profile roots and their descendants case-insensitively with a path separator boundary, including short aliases of roots when available. A name such as `Targrid-backup` remains allowed. Refuse if `blackgrid.exe` is present at the destination. Report the reason through Setup. This is the only script hook; it performs no deletes, moves, launches, registry writes, or uninstall operations. Preserve the structural checks for forbidden installer sections and `ignoreversion` on every bundled file.
- **Rejected:** Tell users not to select the old directory but leave the installer able to overwrite files there. The warning cannot protect silent installs.
- **Reversal cost:** Medium. Removing the guard would leave previously issued installers and automated install commands with different behavior.
- **Important:** Yes. An unsafe destination can leave two uninstallers owning the same files.
- **Chosen by:** User ("Refuse it (guard)").

### D3: Refuse a dirty bundle instead of deleting its old executable

- **Choice:** Treat the application executable as part of the exact bundle inventory. An unexpected `.exe`, in particular the old `blackgrid.exe`, stops the build or packaging check. Document `mise exec -- flutter clean` and rebuilding with the pinned tools for reuse of an old build directory.
- **Rejected:** Silently delete an old executable from the build tree, or filter it from just the ZIP and leave Setup or the loose bundle able to include it.
- **Reversal cost:** Low. This is a build check with no effect on installed user data.
- **Important:** Yes. It changes whether a reused build directory can be packaged.
- **Chosen by:** User.

### D4: Test the compiled installer on hosted Windows

- **Choice:** After `Package`, run the packaged setup only on Windows with `RUNNER_ENVIRONMENT=github-hosted`. Keep probe logs and temporary files in `RUNNER_TEMP`, outside the package. Check the old executable sentinel and both reserved profile destinations with silent `/DIR`. Require Inno's [pre-install refusal exit code 7](https://jrsoftware.org/inno-setup/documentation/topic_setupexitcodes.htm), the reason in the log, and no destination changes. Seed an old registration and both profiles only after confirming there is no pre-existing state. Install to a `Targrid-backup` sibling, check the executable, PE properties and distinct uninstall entry, and reinstall after altering one owned file. Use PowerShell [`Start-Process -Wait`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/start-process#-wait) for the uninstaller: it waits for the process and its descendants, including Inno's [temporary uninstall clone](https://jrsoftware.org/inno-setup/documentation/topic_uninstexitcodes.htm). After the entire process tree exits, require exit 0 and no remaining install directory or uninstall files. Fail with the remaining path if any. Check both profiles and the old registration and files. Do not launch either app or the game.
- **Rejected:** Use only a source-text assertion for the new guard. That cannot prove that the compiled installer invokes the guard for silent installs or that it refuses before writing.
- **Reversal cost:** Low. The probe shares the existing package and needs no external test bundle.
- **Important:** Yes. The owner requires the runtime evidence on Windows CI.
- **Chosen by:** User.

### D5: Refuse pre-rename release tags

- **Choice:** This workflow admits only tagged checkouts whose root Dart package is `targrid`. The release-only guard reads `pubspec.yaml` before installing tools and names the refused tag. A valid Targrid tag runs every gate, including the installer probe. A pushed tag runs the workflow from its tagged commit; this change cannot alter that workflow on pre-rename commits. The old preflight still refuses already published releases. Do not delete, recreate or re-push pre-rename tags. This change adds no backfill path or tag-protection rule.
- **Rejected:** Backfill pre-rename tags using the Blackgrid filenames and older gates.
- **Reversal cost:** Low. Only the admission rule changes; no tags or releases are rewritten.
- **Important:** Yes. It changes what can be published.
- **Chosen by:** User ("Refuse old tags", 2026-11-30).

### D6: Identify outbound icon and map preparation requests as Targrid

- **Choice:** Send `Targrid/0.1.0` on item icon requests and `Targrid/1 independent offline map preparation` for both offline map acquisition and artwork refresh. Use the same map User-Agent in both entrypoints. Change no other request headers, source URLs, downloaded bytes, cache keys, or stored provenance.
- **Rejected:** Retain the old product token as in the original proposal; it would still identify current requests to the provider as Blackgrid.
- **Reversal cost:** Low. The header does not determine pack identity or user data paths.
- **Important:** Yes. A third party sees the product token.
- **Chosen by:** User ("Change to Targrid", 2026-11-30), after the PR review asked about the retained header.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Public name and URLs | Targrid; keep current GitHub URLs | Rename repo or publish old releases again | Medium | Yes | User |
| S2 | Windows product and profile | Separate install and fresh data | In-place upgrade or migration | High | Yes | User |
| S3 | Internal names | Rename Dart packages; keep native interfaces and frozen IDs | Keep both Dart names or rename all interfaces | Medium | Yes | User |
| S4 | Art and images | Keep committed images; change live wordmark text | Remove or replace screenshots now | Low | Yes | User |
| D1 | Installation and data | New UUID, paths and executable; same storage schema | Share or copy Blackgrid profile | High | Yes | User |
| D2 | Install destination | Refuse a legacy install or profile destination | Documentation alone | Medium | Yes | User |
| D3 | Stale executable | Reject unexpected executables; rebuild cleanly | Delete/filter it silently | Low | Yes | User |
| D4 | Installer proof | Test refusal, install, reinstall and uninstall on hosted Windows | Source-only guard test | Low | Yes | User |
| D5 | Release tags before the rename | Refuse before the build, naming the tag | Backfill old Blackgrid packages | Low | Yes | User |
| D6 | HTTP User-Agent product token | Targrid on three outbound request paths | Keep the Blackgrid product token | Low | Yes | User |

## Assumptions

None.

## Carried constraints

- **C1:** Targrid never reads or migrates the previous profile on startup. Kind: invariant. Destination: `spec: specs/local-data-durability/spec.md → Requirement: Targrid has its own local data`.
- **C2:** Targrid's installer ID stays fixed across Targrid releases; its install never shares the old product's program files by default. Kind: invariant. Destination: ADR 0054.
- **C3:** Setup refuses protected destinations before writing files. Kind: invariant. Destination: `spec: specs/release-packaging/spec.md → Requirement: The installer installs per user and keeps user data`.
- **C4:** Retain native DLL names, FFI, method channels, environment variables, tool-cache directories, the build stamp path, `BLACKGRID_VERSION`, data provider identifiers and published asset IDs. Kind: invariant. Destination: ADR 0054.
- **C5:** The release bundle cannot contain a second executable left by an earlier build. Kind: invariant. Destination: `spec: specs/release-bundle-integrity/spec.md → Requirement: Bundle inventory is exact`.
- **C6:** The legacy profile remains opaque to Targrid, even if retired token files remain in it. Kind: deliberate gap. Destination: `doc comment: lib/data/local_paths.dart LocalPaths.resolve`.

## Diagrams (FULL)

T1: Build and release components.

```mermaid
flowchart LR
  C[CMake Windows target] --> B[Release bundle]
  B --> V[Bundle check]
  V --> P[Packaging]
  P --> T[Hosted installer probe]
  T --> R[Tagged release publish]
```

T2: Each executable owns its own profile.

```mermaid
flowchart LR
  B[Existing blackgrid.exe] --> BP[Blackgrid profile]
  T[targrid.exe] --> TP[Targrid profile]
  TP --> D[targrid.sqlite and sidecars]
  TP --> L[Scan logs, frames and icon cache]
```

T4: Setup uses the selected target, not the old AppId, to check for a collision.

```mermaid
flowchart LR
  U[Default, wizard selection or silent /DIR] --> G[Read-only pre-install check]
  G -->|conflict| E[Reason and refusal]
  G -->|allowed| I[Write Targrid files and own uninstall entry]
  I --> S[Targrid shortcuts]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Blackgrid installation and profile | Existing Blackgrid installer and app own their respective files | Independent of Targrid | Owner may uninstall the old program. Its user data remains. | Existing files and Blackgrid uninstall entry |
| Targrid program files, shortcuts and uninstall entry | Targrid Setup | Fixed install identity across Targrid versions | Targrid Setup replaces its files; its uninstaller uses its own log | Targrid AppId and Inno uninstall log |
| Targrid SQLite and its journals | Existing Drift adapter for the active profile | Per user; survives reinstall and app restart | Existing explicit schema upgrades only; no fallback | `%LOCALAPPDATA%\Targrid\targrid.sqlite` |
| Targrid diagnostics and item icons | Existing scan writers and icon cache, in their own directories | Existing retention rules | Existing rotation and cache rules | Paths from `LocalPaths` |
| Release products | Existing package command | One build of a clean tagged or PR commit | Rebuild and repackage; no update to old releases | Checked bundle, build stamp and `SHA256SUMS.txt` |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Startup | Targrid root or database cannot be opened | Show the existing startup storage error and retry through the same Targrid path | Yes; no legacy-profile fallback | User |
| Setup | Selected path is protected | Stop before installing and name the conflict. Start Setup again with a separate directory. | Yes | Interactive user or silent caller/CI log |
| Bundle checker | Old exe remains in a reused Release directory | Report the extra filename. Clean the build output, then rebuild. | Yes | Developer or CI |
| Hosted probe | Run outside hosted CI, missing refusal, incorrect PE fields, refused valid path, or changes to sentinel files or the old uninstall key | Do not start Setup off a hosted runner. On CI, fail the gate with the case and Setup log and publish nothing. | Yes, on a fresh runner | PR checks or release run |
| Release admission | A manual run names a pre-rename tag | Refuse, naming the tag before installing build tools; there is no backfill path | Retrying the same tag cannot pass | Release operator |
| Packaging or publishing | Filename mismatch or an incomplete package | Existing checks fail without publishing a new release | Existing retry rules apply | Release operator |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| New profile selection | One Windows path response, one data root, one database open | No scan or second candidate | Existing startup behavior | Old profile size does not change this work |
| Setup admission | One destination, two protected roots and their optional short names, one legacy executable presence check | One refusal or allow result before writes | Inno's existing install lifecycle | No walk of the old profile or program directory |
| Hosted probe | One packaged setup, fixed refusal cases, two successful setup invocations, one uninstall, all serial | Unexpected result fails. The uninstall check waits for process-tree completion, then reports any remaining install path. | A ten-minute hosted step timeout is only a hang guard. There is no elapsed-time assertion or polling. | Fixed small legacy/profile fixtures; successful installs write the existing packaged payload |
| Bundle check | Existing file list and expected inventory; one new extension check per entry | Extra executable fails inventory | Existing gate deadline | Same traversal; no extra file reads for unknown executables |

## Flow & State Gaps (FULL)

- First startup and restart use only the new database. A partial first launch leaves normal SQLite recovery on the next Targrid start; it never creates a link or marker in the old profile. Normal game-log replay can repopulate facts from logs the game still has. It does not restore saved choices or history from Blackgrid.
- Both installed products can remain on the machine. Old LNK files, taskbar pins and scripts continue to target the old executable; they never redirect. The Release Notes and README install section tell users to close Blackgrid before opening Targrid, so users do not run two live scanners or screenshot cleanups against the same game folders. A ZIP has no uninstall entry; extract it to a separate directory. Targrid does not delete old retired tokens; the new profile starts without them.
- Setup checks the final destination before the `[Files]` entries run. It does not lock the directory against concurrent local edits, resolve arbitrary reparse aliases, or inspect a foreign uninstall log when someone has already removed its executable. A denial does not close the old app or touch either uninstall log.
- A dirty build or package cannot silently ship either old or extra executables. Keep the current clean-tree and build stamp checks; no change to the package's retry or cleanup order.
- The PR and release publishing run the same Windows gates. The probe runs after packaging and before upload. Before every push, including the archive push, wait for the gaming check to clear and run the configured local pre-push validation. Installer and qualification evidence comes from hosted CI before archive and merge readiness. No live-game verification.
- Manual runs from `main` refuse pre-rename tags. A tag push selects the tagged commit's own workflow; this change does not change old workflows or the repository's tag protections.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Separate install and profile identities | Yes | Shared identity would replace the old install or disclose old data to the new app | A different owner-approved upgrade policy |
| Read-only Setup admission check | Yes | With `/DIR`, a separate ID alone still lets both uninstallers own the same files | An installer with no custom destination support |
| Package inventory rejects extra executables | Yes | Packaging includes all bundle files (`tool/release/src/package_step.dart:86-94`); a stale exe could ship in both formats | Packaging and loose output both gain a different enforced exact inventory |
| Data migration, compatibility executable or automatic uninstall | No | Owner rejected migration and wants the old product untouched | A new owner decision and reviewed migration design |
| New native branding protocol or rebuilt artwork | No | UI copy and executable metadata are sufficient; the icon contains no letters | Separate owner-approved branding work |

## Risks / Trade-offs

- Saved settings, pins, progress, scan history and data paths start fresh. Put this in the Release Notes and README before instructions to download or uninstall either product.
- The Blackgrid Start menu and Installed apps entries remain until the user removes the old install. The release notes name the Windows control to use and distinguish ZIP users. A new installation gets its own entries rather than reusing or deleting the old ones.
- Published automation relying on old filenames must change to `targrid.exe` or `Targrid-<version>-windows-x64` as appropriate. Do not retag historical releases. The repository URLs, badge, issue-form links, release links, origin and historical evidence links get a separate rename pass after GitHub changes the slug.
- The README screenshots still show the old name by the owner's decision. The current doc identifies them as earlier captures. The text-free application icon and its provenance keep the same hashes.
- The hosted check uses synthetic state. It proves the compiled version metadata, allowed and refused installs, and uninstall behavior without claiming a user inspected the desktop or ran a real game session.

## ADRs

- **In force, constraining this change:** ADRs 0003 (database location and schema policy), 0025 (packaging and installer policy), 0026 (publish gates), 0027 and 0028 (icon integrity), 0029 and 0051 (release notes without a release), and 0046 (local progress and native local-data channel).
- **To record during apply:** ADR 0054 replaces ADR 0003's path and ADR 0025's product-specific AppId, default destination, artifact names, and prohibition on all installer code. It permits only the read-only pre-install guard. It partly supersedes ADR 0026's release admission and upload placement: the current workflow refuses pre-rename tags and requires the hosted installer probe before upload. The no-delete and no-uninstall-hook rules, per-user permissions, schema upgrades within a product, and existing hash and signing decisions remain. Index the partial supersessions in `openspec/architecture.md` without changing accepted ADR files.
- The installer script test reads the new GUID from ADR 0054 and checks that it differs from the legacy GUID in ADR 0025.
