# Rename Blackgrid to Targrid

## Why

The owner chose Targrid on 2026-11-30 to avoid a conflict with the UK BLACKGRID filing in classes 9, 41 and 42. This is a standalone change outside M11 and advances no milestone exit criterion.

## What Changes

- Use Targrid in the Windows title and executable properties, the app header and startup screen, Settings, prompts, installer, shortcuts, release artifacts and current docs.
- **BREAKING:** Targrid installs separately and starts with a new local data directory and database. It does not read, move, import or delete the Blackgrid profile. An existing Blackgrid installation, shortcuts and data remain in place.
- **BREAKING:** The executable becomes `targrid.exe`. Rename the unpublished Dart packages to `targrid` and `targrid_progress` and update their callers. Keep the native DLLs, FFI names, method channels, environment variables and asset IDs.
- Use Targrid in the HTTP User-Agent sent by item icon downloads and the offline map preparation tools. Keep their sources, caching and provenance unchanged.
- Keep the hex icon, provenance, historical records and the existing image files, including the two README screenshots. Do not redesign the brand.
- Refuse release runs for pre-rename tags. Published Blackgrid releases stay as they are.
- Leave `sh1ny/blackgrid` links and the Git remote as they are. The owner will rename the repository separately after merge. Add no website and do not bump the version or publish a release.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `player-facing-text`: name the current app Targrid in visible titles, settings and instructions.
- `app-icon`: retain the icon and layout with the Targrid wordmark and executable.
- `map-help`: preserve the screenshot instructions and the no-live-capture wording under the new name.
- `settings-page`: name Targrid in the warning about interrupted replay.
- `local-data-durability`: give Targrid its own data path. Preserve durability within a Targrid profile without migrating Blackgrid data.
- `scan-frame-recording`: write recording sessions under the Targrid profile.
- `release-packaging`: give the bundle and installer Targrid names and a separate Windows install identity.
- `interface-theme`: keep the wordmark in capitals as `TARGRID`.
- `release-bundle-integrity`: check the renamed executable without weakening bundle verification.
- `release-publishing`: refuse pre-rename tags and verify the exact names produced by Targrid packages.
- `continuous-integration`: qualify the renamed executable, including the non-ASCII path check.
- `item-icons`: identify icon downloads to tarkov.dev as Targrid.
- `prepared-map-packs`: identify offline input acquisition and artwork refresh requests as Targrid.

## Impact

Flutter application and workspace packages, the Windows runner and installer, CI and release tooling, and current documentation. Existing user scripts and taskbar pins targeting `blackgrid.exe` do not launch Targrid. Historical releases and frozen fixtures are unchanged.

The owner approved reusing Orca's precreated `feat/rename-to-targrid` branch under the standing exception in item 50. The manual branch gate confirmed a clean checkout at `69904450`, equal to `main` and refreshed `origin/main`, with no existing or archived change of this name. The pinned Specwright binary reported `0.39.1`, interface 3.

## Decision Making

DECISION_MAKING: important

Source: setting

### S1: Rename the current product without changing the repository address

- **Choice:** Use Targrid in current product text and distribution. Leave repository URLs, old release records and provenance intact. Do not add a website or version bump.
- **Rejected:** Rename the repository or republish earlier versions in this change. The owner will rename the repository separately.
- **Reversal cost:** Medium. Published names and download links would need another cutover.
- **Important:** Yes. The public name changes.
- **Chosen by:** User.

### S2: Give Targrid its own Windows identity and profile

- **Choice:** Rename the executable, installation directory, installer identity, data directory and database. Start fresh and leave the old installation and data alone.
- **Rejected:** Upgrade Blackgrid in place, keep its data paths, or migrate its data. The owner chose "Rename all, no migration."
- **Reversal cost:** High. A second change would affect two live profiles and two installed products.
- **Important:** Yes. This changes user data and installer contracts.
- **Chosen by:** User.

### S3: Rename the Dart packages, not the native interfaces

- **Choice:** Use `targrid` and `targrid_progress` for the Dart packages. Keep current DLL and FFI names, method channels, environment variable names, asset IDs and provenance.
- **Rejected:** Keep the Dart package names or rename all internal identifiers in one sweep. The former leaves the old core package identity; the latter breaks unrelated tooling and changes frozen inputs.
- **Reversal cost:** Medium. The workspace and its callers must change together.
- **Important:** Yes. Package imports and tool interfaces bind callers.
- **Chosen by:** User.

### S4: Keep the committed art and screenshots

- **Choice:** Keep the hex icon, the two README images and the historical mockups. Change the live wordmark as text only.
- **Rejected:** Replace or remove existing README screenshots now. The owner said, "We will do them later."
- **Reversal cost:** Low. The current screenshot links can receive new captures independently.
- **Important:** Yes. The README will still show the old title and wordmark in the images.
- **Chosen by:** User.

## Release Notes

Blackgrid is now Targrid. Targrid starts fresh and does not copy your settings, pins, item history, or progress. Your old data stays in `%LOCALAPPDATA%\Blackgrid`.

### Changed

- Targrid installs separately and starts with no settings, pins, item history or progress copied from Blackgrid. Your old data remains in `%LOCALAPPDATA%\Blackgrid`.
- The new executable is `targrid.exe`. Update scripts and shortcuts that should launch Targrid. The new ZIP and setup filenames start with `Targrid-`.
- To remove the installed copy of Blackgrid, open Windows **Settings > Apps > Installed apps**, find **Blackgrid**, and choose **Uninstall**. If you used the Blackgrid ZIP, remove its extracted program folder instead.
- Close Blackgrid before starting Targrid. Targrid leaves the old profile untouched, including any retired credential files it still contains.
