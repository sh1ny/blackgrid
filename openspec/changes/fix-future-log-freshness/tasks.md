# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| audio-alerts: Only fresh log events fire alerts | Live event | `test/application/alerts_controller_test.dart` | `a transition logged 2 s ago plays` | green |
| audio-alerts: Only fresh log events fire alerts | Replay at startup | `test/application/alerts_controller_test.dart` | `a replayed transition logged 20 minutes ago plays nothing` | green |
| audio-alerts: Only fresh log events fire alerts | Log time in the future | `test/application/alerts_controller_test.dart` | `a transition with a future log time plays nothing` | red |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | A live raid ends | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: A live raid ends` | green |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | A raid ended by a client restart | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: A raid ended by a client restart` | green |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Raid ending logged in the future | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: Raid ending logged in the future` | green (existing behavior; add coverage) |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Restart queue logged in the future | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: Restart queue logged in the future` | green (existing behavior; add coverage) |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Actual restart ending logged in the future | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: Actual restart ending logged in the future` | green (existing behavior; add coverage) |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Replay at start-up | `test/application/raid_lifecycle_controller_test.dart` | `cleanup skips startup and reconnect-only raids` | green |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Blackgrid opens mid-raid | `test/application/raid_lifecycle_controller_test.dart` | `cleanup skips startup and reconnect-only raids` | green |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Switched on after the raid ended | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: Switched on after the raid ended` | green |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | Matching aborted | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: Matching aborted` | green |
| screenshot-cleanup: Only a fresh raid ending starts a cleanup | The same raid ends again | `test/application/screenshot_cleanup_controller_test.dart` | `screenshot-cleanup: The same raid ends again` | green |

## 1. Share log freshness

- [ ] 1.1 Update the fixed-clock rule and match-found cases first. Confirm that rejecting a future log time fails before the production change. Add offline cases for the three unchanged cleanup paths with future timestamps.
- [ ] 1.2 Reject future times in `isFreshLogTime`, document C1 and C3 there, and call it directly for normal cleanup endings and restart queues. Preserve C2 and C4 in the cleanup delta and implementation. Run the affected rule, alerts, cleanup and lifecycle tests; mark the changed scenario green.

## Workflow follow-up

- Watch checks and reviews, then archive on the PR branch and sync C2 and C4 to the canonical cleanup spec. Leave merge to the owner.
