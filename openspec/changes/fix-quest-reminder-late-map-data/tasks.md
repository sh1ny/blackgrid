# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| `audio-alerts` → Quest items reminder fires once per queue for item objectives on the map | A plant objective on the queued map | `test/application/alerts_controller_reminders_test.dart` | quest items plays at most once per queue | green |
| same | Objective already done | `test/application/alerts_controller_reminders_test.dart` | a finished objective stays quiet | green |
| same | Map changes in the same queue | `test/application/alerts_controller_reminders_test.dart` | quest items plays at most once per queue | green |
| same | Unknown map | `test/application/alerts_controller_reminders_test.dart` | an unknown map stays quiet | green |
| same | Map or quest data unavailable | `test/application/alerts_controller_reminders_test.dart` | quest items waits for map, quest or progress data | green |
| same | Map data arrives after the queue identifies the map | `test/application/alerts_controller_reminders_test.dart` | late map data clears the quest note without playing the alert | green |

## 1. Observe quest map data

- [x] 1.1 Add the late-map regression with real Map and Alerts controllers, an offline pack and a fake clock. Confirm that only publishing Map data after a queue leaves the note stuck before the fix.
- [x] 1.2 Move objective lookup into `MapController` and wire its quest-only notifications to Alerts. Remove the old parser and migrate its and `markersFor`'s coverage to the query tests. Keep C1 in the delta and document C2, C3 and C4 in the controller code. Run the reminder and map controller tests and turn the late-map row green.

## Workflow follow-up

- Pass pre-ship review, open the PR for #123 and address Codex and KintsugiReview.
- Archive on the PR branch and wait for CI on the archive head. The owner merges. No live-game test was run.
