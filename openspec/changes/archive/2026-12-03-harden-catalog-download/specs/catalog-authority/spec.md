# Catalog authority delta

## ADDED Requirements

### Requirement: Catalog responses have a decoded byte limit

The catalog client SHALL accept at most 32 MiB of decoded bytes from the `items` endpoint and 4 MiB from each other endpoint, including optional dictionaries. If a body exceeds its limit, the client SHALL stop reading it and the refresh SHALL keep the last good catalog unchanged.

#### Scenario: Catalog body fits the limit
- **WHEN** a refresh receives valid responses whose decoded bodies fit the limit, including one body exactly at the limit
- **THEN** the refresh accepts the catalog and publishes it as `current`

#### Scenario: Required dataset exceeds the limit
- **WHEN** a required dataset exceeds the limit across streamed chunks without an oversized `Content-Length` warning
- **THEN** the client stops reading the body, the refresh reports invalid item data, and the previous catalog stays in use and stored

#### Scenario: Optional dictionary exceeds the limit
- **WHEN** one optional dictionary exceeds the limit and the required datasets are valid
- **THEN** the client stops reading the body, the refresh reports invalid item data, and the previous catalog stays in use and stored

### Requirement: Catalog refresh revalidates stored endpoint bodies

The catalog client SHALL send the stored ETag as `If-None-Match` only for the matching mode and endpoint. A valid `304 Not Modified` SHALL reuse that stored body and keep its ETag unless the response supplies a new one. A `200 OK` SHALL replace the body and replace or clear its ETag. The catalog and its validators SHALL be saved together only after validation. A successful revalidation counts as a validated download for catalog authority.

#### Scenario: Unchanged catalog stays in use
- **GIVEN** a stored catalog with ETags for all its endpoint bodies
- **WHEN** a refresh sends those ETags as `If-None-Match` and all endpoints answer `304`
- **THEN** the catalog facts and revision are unchanged, the catalog is `current` for 24 hours from revalidation, and omitted response ETags leave the stored values in place

#### Scenario: Changed dataset replaces the matching stored data
- **GIVEN** a stored catalog with ETags
- **WHEN** a refresh receives a changed valid dataset with `200` and another dataset answers `304`
- **THEN** the new catalog uses the changed dataset and the stored unchanged dataset, and subsequent requests use each endpoint's updated validator or omit it if its `200` supplied none

#### Scenario: Revalidation cannot use a different mode's cache
- **WHEN** a mode has no stored body for a required endpoint and it answers `304`
- **THEN** no `If-None-Match` is sent for that endpoint, the refresh fails, and it does not use a different mode's body or replace that mode's catalog

#### Scenario: Invalid replacement does not advance validators
- **GIVEN** a stored catalog with ETags
- **WHEN** a refresh receives a new ETag with a required `200` body that fails validation
- **THEN** the refresh keeps the stored catalog and the next request still uses the previous ETag

#### Scenario: Catalog saved before revalidation was added
- **WHEN** an existing profile opens a catalog saved without validators
- **THEN** that catalog remains available to use and the next refresh makes unconditional requests
