# Tasks

## Test map

No spec delta. Existing requirements remain covered by `pendingConfigDoesNotContaminateBaseline`, `metadataPreservationRejectsDrift`, and the staged publication, full preparation and downloaded workflow qualification tests.

## 1. Right-size the compatibility fixtures

- [ ] 1.1 Use the two reported Windows timeouts as red evidence; retain the existing compatibility and drift assertions and require exact frozen calibration after renewal. Verify with `test/maps/artwork_compatibility_test.dart` after changing its setup; do not repeat the known timeout to confirm it.
- [ ] 1.2 Materialize the historical calibration directly and build one compatibility baseline; avoid building unused staged publication fixtures. Add the existing rebuild hang guard to the qualifying shared-cost tests that still use the two-minute fallback. Verify the compatibility file, all affected qualification tests, and static analysis.
- [ ] 1.3 After the gaming and process checks, use `mise run maps:check` if the pinned cache is needed, time the fixed file and `mise run test:qualification`, and record their results. Verify the proposal release notes with `mise run release-notes -- --check openspec/changes/fix-compat-test-timeout/proposal.md`.

## Workflow follow-up

- Run pre-ship review before opening the PR. Address Codex and KintsugiReview, archive on the PR branch, and leave the merge to the owner.
