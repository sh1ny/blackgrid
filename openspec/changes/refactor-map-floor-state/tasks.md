# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| map-controls → Auto follows the sampled player position | Position changes at the same height | `test/maps/map_controls_test.dart` | Auto follows Reserve and Streets independently | green |
| map-controls → Auto follows the sampled player position | Height-only extent | `test/maps/map_controls_test.dart` | Auto follows Reserve and Streets independently | green |
| map-controls → Auto follows the sampled player position | Overlapping extents | `test/maps/map_floors_test.dart` | narrowest extent and stable floor id win in either order | green |
| map-controls → Auto follows the sampled player position | Unknown height | `test/maps/map_controller_test.dart` | manual floors disable follow until explicit reenable; unknown is not zero | green |
| map-controls → Auto follows the sampled player position | Exclusive map | `test/maps/map_floors_test.dart` | exclusive selection resolves a known gap to base | green |
| map-controls → Auto follows the sampled player position | Position received while the map loads | `test/maps/map_controller_test.dart` | latest position during load determines the first artwork demand | red |
| map-controls → Auto follows the sampled player position | Changing maps before the map binds | `test/maps/map_controller_test.dart` | switching maps before bind clears the pending position | red |

## 1. Own floor state and replay the early position

- [ ] 1.1 Add the held-load regressions and run the focused `map_controller_test.dart` cases before production edits. Confirm the first artwork demand fails on the old code. Check that changing maps or clearing the pending sample still suppresses replay, and that reinitializing retains Auto-off.
- [ ] 1.2 Put pure floor transitions and explicit-first marker ownership in `map_floors.dart` (C1, C3). Remove the four listed public members, retaining toggle behavior and migrating scene and fixture test callers. Add pure transition coverage for manual no-op, sample resolution with Auto off, resuming Auto, and ownership; verify with the floor and marker tests.
- [ ] 1.3 Bind the latest position in `MapController` before its first scene demand (C2), retain the prescribed per-map state (C4), and invalidate only on a visibility change within the same policy (C5). Pass the state to the workspace, rail and preview without moving keys or focus. Run the controller, scene, floor and rail caller tests and mark both new rows green.

## Workflow follow-up

- Run the Specwright pre-ship review and the offline pre-push gate. Watch the PR and archive on its branch after review and CI pass. The owner merges.
