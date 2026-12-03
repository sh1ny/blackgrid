# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| Catalog responses have a decoded byte limit | Catalog body fits the limit | `test/data/catalog_download_test.dart` | `each byte limit accepts an exact body and rejects one more byte` | green |
| Catalog responses have a decoded byte limit | Required dataset exceeds the limit | `test/data/catalog_download_test.dart` | `required oversize stops streaming and preserves the catalog` | green |
| Catalog responses have a decoded byte limit | Optional dictionary exceeds the limit | `test/data/catalog_download_test.dart` | `dictionary oversize stops streaming and preserves the catalog` | green |
| Catalog refresh revalidates stored endpoint bodies | Unchanged catalog stays in use | `test/data/catalog_download_test.dart` | `304 after reopening keeps facts and renews authority` | green |
| Catalog refresh revalidates stored endpoint bodies | Changed dataset replaces the matching stored data | `test/data/catalog_download_test.dart` | `mixed 200 and 304 replaces data and commits the matching validators` | green |
| Catalog refresh revalidates stored endpoint bodies | Revalidation cannot use a different mode's cache | `test/data/catalog_download_test.dart` | `a 304 cannot use another mode's catalog` | green |
| Catalog refresh revalidates stored endpoint bodies | Invalid replacement does not advance validators | `test/data/catalog_download_test.dart` | `invalid 200 keeps the stored catalog and validator` | green |
| Catalog refresh revalidates stored endpoint bodies | Catalog saved before revalidation was added | `test/data/migration_test.dart` | `v11 catalog stays usable and revalidates only after a new tagged download` | green |

## 1. Record catalog storage decision

- [x] 1.1 Write ADR-0061 and update the architecture index and catalog rows for C2 and C5. Check ADR-0003's partial supersession and the links in `openspec/architecture.md`.

## 2. Bound and revalidate catalog downloads

- [x] 2.1 Write the offline fake-HTTP and Drift regressions in the test map. Run the new missing-behavior tests against the old client and record their failures. Also cover an encoded gzip body that only exceeds the limit after decoding on loopback, and a failed store write that leaves the old validator in use.
- [x] 2.2 Implement conditional GET and bounded decoded streaming in `fetchConditionalBytes`, document C1 and C4, and use the shared code for the catalog. Wire accepted sources into the existing normalization path. Run the cap, gzip, 304 and existing catalog client tests.
- [x] 2.3 Add and generate the schema 12 migration. Store tagged sources and normalized snapshots in one transaction, project the normalized and source columns independently (C6), and keep the catalog controller's publication fence. Run the test map against the real store and the existing catalog/controller/migration tests, then flip every passing row to green.

## Workflow follow-up

- Run pre-ship review, open the PR, and address Codex and KintsugiReview feedback.
- Archive on the PR branch after reviews settle, and verify CI on the archive head. The owner merges the PR.
