# Spec delta

## MODIFIED Requirements

### Requirement: Bundle inventory is exact
The integrity check SHALL compare the bundle's application executable, native libraries and models against the expected inventory. The inventory is `targrid.exe`, the vision files, the panel OCR library, the capture library and its hash binding, the Flutter engine, the native-asset libraries, and the app-local Visual C++ runtime libraries. The vision files SHALL include the inspection marker template and its metadata. The check SHALL fail on any missing expected file and on any unexpected `.exe`, `.dll` or `.traineddata`.

#### Scenario: Complete bundle passes inventory
- **WHEN** the check runs on a Release bundle produced by this build
- **THEN** the inventory step passes and the report lists every expected file with its SHA-256

#### Scenario: Unexpected DLL
- **WHEN** an extra `.dll` is present in the bundle directory
- **THEN** the check fails, naming that file as unexpected

#### Scenario: Previous executable left in the bundle
- **WHEN** the checked directory contains both `targrid.exe` and `blackgrid.exe`
- **THEN** the check fails and names `blackgrid.exe` as unexpected

#### Scenario: Missing expected file
- **WHEN** the OCR model has been removed from the bundle
- **THEN** the check fails, naming the model as missing

#### Scenario: Capture library missing
- **WHEN** `blackgrid_capture.dll` or its `.sha256` binding has been removed from the bundle
- **THEN** the check fails, naming the removed file as missing

#### Scenario: Marker template missing
- **WHEN** the inspection marker template or its metadata has been removed from the bundle
- **THEN** the check fails, naming the removed file as missing

### Requirement: Bundled game artwork is covered by notices
For each bundled file derived from game artwork, the check SHALL confirm that `THIRD_PARTY_NOTICES.md` has an entry naming the file, its SHA-256, the SHA-256 of the user-supplied source screenshot, and its recipe, and stating that it is game UI artwork captured by the user and not covered by Targrid's licence.

#### Scenario: Marker notice complete
- **WHEN** the notices entry for the marker template names its file, its SHA-256 and the source screenshot's SHA-256
- **THEN** the notices step passes for the template

#### Scenario: Marker notice stale
- **WHEN** the marker template is regenerated and the notices entry still names the old SHA-256
- **THEN** the check fails, naming the marker template

### Requirement: The executable carries the committed application icon
The integrity check SHALL compare the icon group of the bundle's `targrid.exe` with `windows/runner/resources/app_icon.ico`, matching images by (width, height, bit depth), a stored 0 read as 256. Each size SHALL appear once per side, whatever its bit depth, and each embedded image SHALL equal the `.ico` image with the same key, byte for byte. A size repeated on one side, a key on one side only, unequal bytes or no readable icon group SHALL fail the step, naming the size, key or reason.

#### Scenario: Icon matches
- **WHEN** the bundle was built from a checkout whose `.ico` holds the ten required sizes
- **THEN** the `app-icon` step passes, listing the ten sizes

#### Scenario: Stale executable icon
- **WHEN** the executable still embeds the Flutter default icon: ten images, 256 px plus 16, 32 and 48 px at 4, 8 and 32 bpp each
- **THEN** the `app-icon` step fails, naming the duplicate sizes 16, 32 and 48 and the sizes missing from the executable (20, 24, 40, 64, 96, 128), and the check exits non-zero

#### Scenario: No icon resource
- **WHEN** the executable has no icon group resource, or its resource directory is malformed
- **THEN** the `app-icon` step fails with an unreadable result, and the check neither throws nor reads out of range
