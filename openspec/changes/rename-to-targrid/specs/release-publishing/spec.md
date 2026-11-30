# Spec delta

## MODIFIED Requirements

### Requirement: A release holds exactly the packaged assets
The published release SHALL have exactly three assets: `Targrid-<version>-windows-x64.zip`, `Targrid-<version>-windows-x64-setup.exe` and `SHA256SUMS.txt`, the files packaging wrote for the tagged commit. Before the release is created, the publishing step SHALL verify `SHA256SUMS.txt` against the digest the build job reported and every file against `SHA256SUMS.txt`, and SHALL refuse a missing, extra or mismatching file.

#### Scenario: Assets published
- **WHEN** `v0.6.0` is published
- **THEN** its release lists `Targrid-0.6.0-windows-x64.zip`, `Targrid-0.6.0-windows-x64-setup.exe` and `SHA256SUMS.txt`, and each file's SHA-256 matches its line in `SHA256SUMS.txt`

#### Scenario: Asset altered between jobs
- **WHEN** the setup the publishing step receives does not match its line in `SHA256SUMS.txt`
- **THEN** publishing fails naming the file, and no release or draft is created

#### Scenario: Whole set replaced between jobs
- **WHEN** the publishing step receives a zip, a setup and a `SHA256SUMS.txt` that agree with each other, but that `SHA256SUMS.txt` does not match the digest the build job reported
- **THEN** publishing fails naming `SHA256SUMS.txt`, and no release or draft is created

#### Scenario: Asset missing
- **WHEN** the publishing step receives no zip
- **THEN** publishing fails naming the missing file, and no release or draft is created
