# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| `runtime-map-data` → Last-good data and honest fallback | Old cache and failure | `test/application/live_map_data_controller_test.dart` | `a cache shows at once and supplies validators to the refresh`; `a failed refresh keeps the cache and reports the failure` | green |
| `runtime-map-data` → Last-good data and honest fallback | Cache unavailable | `test/application/live_map_data_controller_test.dart` | `file-backed artwork without a mode cache keeps the labelled bundled marker fallback` | green |
| `runtime-map-data` → Last-good data and honest fallback | First run without artwork or cache | `test/application/app_services_refresh_test.dart` | `first run without map artwork still refreshes marker data automatically and manually` | red |
| `runtime-map-data` → Last-good data and honest fallback | Artwork unavailable | `test/application/app_services_refresh_test.dart` | `verified artwork makes the map available with cached markers for the same mode` | red |
| `runtime-map-data` → Last-good data and honest fallback | Broken bundle | `test/application/app_services_refresh_test.dart`; `test/application/live_map_data_controller_test.dart` | `prepared pack load failures make map data unavailable`; `a broken pack reports the map unavailable and does no work` | green |
| `runtime-map-data` → Last-good data and honest fallback | Map artwork is installed without a marker refresh | `test/application/app_services_refresh_test.dart` | `verified artwork makes the map available with cached markers for the same mode` | red |

## 1. Admit markers from metadata

- [ ] 1.1 Add both service regressions against a downloaded-art pack, using fixture inputs and an explicit signal for refresh work. Run the new tests before the fix and record the erroneous marker status on both paths.
- [ ] 1.2 Remove the artwork-availability gate from marker selection without changing the broken-pack gate or verified artwork handoff. Run the new service tests and mark their rows green when they pass. Carry C1 and C2 in `specs/runtime-map-data/spec.md`.
- [ ] 1.3 Run the service and marker-controller test files, including the unchanged scenarios in the table, and the repository analyzer. Validate the OpenSpec delta and release notes.

## Workflow follow-up

- Ship after the bounded pre-ship review; archive on the PR branch after review and code CI settle. The owner's full clean-profile download and live-game checks are not part of offline verification.
