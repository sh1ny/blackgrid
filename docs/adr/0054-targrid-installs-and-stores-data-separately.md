# 0054 - Targrid installs and stores data separately

- Status: accepted
- Date: 2026-11-30
- Supersedes: [0003](0003-single-drift-sqlite-store.md), database path only; [0025](0025-release-packaging.md), product identity, package names and the prohibition on all installer code only; [0026](0026-releases-published-by-a-tag-workflow.md), release admission and placement of the guarded upload only
- Source: `rename-to-targrid`, decisions D1–D6

## Context

Blackgrid is now Targrid. The owner chose a fresh installation and local profile, with no migration of the old files. A new installer ID keeps the products distinct in Windows, but a custom install directory can still put two uninstallers in charge of the same files.

## Decision

- Targrid Setup's `AppId` is `{364E4006-9FA2-44A3-81FC-D7ADCF833EF2}`. Keep it fixed across Targrid releases. Setup still installs per user without elevation. Its default path is `%LOCALAPPDATA%\Programs\Targrid`, and its shortcuts point to `targrid.exe`. It does not replace or uninstall Blackgrid.
- The only installer code is a read-only destination check in `PrepareToInstall`. It rejects a destination containing `blackgrid.exe` and destinations in either product's local data profile before Setup installs files. Install-delete, uninstall-delete and uninstall-run entries remain forbidden. Targrid uninstall removes only what Targrid Setup installed.
- Targrid opens `%LOCALAPPDATA%\Targrid\targrid.sqlite` and puts its caches and diagnostics below `%LOCALAPPDATA%\Targrid`. It does not open, copy, or delete the Blackgrid profile. The database schema and upgrades within a profile do not change.
- Package names start with `Targrid-<version>-windows-x64`; the ZIP's root is `Targrid-<version>/`. SHA-256, build stamp, compiler pin and signing rules are unchanged. Reject any extra executable left in a reused build bundle.
- The Dart packages are `targrid` and `targrid_progress`. Native DLL names, FFI exports, method channels, `BLACKGRID_*` environment and build variables, tool-cache directories, build stamp path, import identifiers, and published asset IDs and provenance are unchanged. Only the User-Agent product token changes for item icon downloads and offline map source fetches.
- Hosted Windows checks the compiled installer's refusals, a separate install, a reinstall and an uninstall before a release can upload. It uses synthetic fixtures and does not launch either app or the game.
- Only Targrid tags can publish through the current release workflow. Refuse pre-rename tags before the build, including manual retries. Existing releases and asset names stay unchanged.

## Consequences

Targrid does not inherit Blackgrid settings, progress, pins or history. Blackgrid and its existing shortcuts stay until the user removes the old program. Neither uninstaller deletes its product's local data. For a portable installation, use a different extracted folder. Changing the installer ID again would create another installed product, not an upgrade.
