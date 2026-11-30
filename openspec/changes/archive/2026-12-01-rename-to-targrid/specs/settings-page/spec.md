# Spec delta

## MODIFIED Requirements

### Requirement: Replay recovery is explicit
The section SHALL warn that closing Targrid stops replay and that the player must replay again from the same date to finish it. An interrupted or failed replay result SHALL show its original selected retry date.

#### Scenario: Replay recovery guidance
- **WHEN** a replay selected from October 20 fails or is interrupted
- **THEN** its result identifies October 20 as the retry date, and the section explains that closing Targrid stops replay and requires replaying again from the same date
