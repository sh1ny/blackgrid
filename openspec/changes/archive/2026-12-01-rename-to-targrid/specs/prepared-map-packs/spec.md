# Spec delta

## ADDED Requirements

### Requirement: Offline map preparation requests identify Targrid
When acquiring inputs or refreshing artwork, the map preparation tools SHALL identify their source requests with `User-Agent: Targrid/1 independent offline map preparation`. The product token SHALL NOT change source URLs, stored provenance, hashes, or the offline reproducibility check.

#### Scenario: An offline map preparation fetch identifies Targrid
- **WHEN** map preparation downloads a source for input acquisition or an artwork refresh
- **THEN** its GET carries `User-Agent: Targrid/1 independent offline map preparation`
