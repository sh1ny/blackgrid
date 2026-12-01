# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| Backend log notification lines become raid-exit events | Raid exit | `test/data/game_log/game_log_parsers_test.dart` | userMatchOver line becomes raid exit | green |
| Backend log notification lines become raid-exit events | Other notification | `test/data/game_log/game_log_parsers_test.dart` | other payload types produce nothing | green |
| Backend log notification lines become raid-exit events | Raid exit while a backend task waits | `test/data/game_log/session_log_reader_events_test.dart` | raid exit publishes while backend task waits for application | red |
| Older session folders can be read once on request | Same identities as a live read | `test/data/game_log/session_folder_read_test.dart` | one-shot read matches live read identities and times | red |
| Older session folders can be read once on request | Folder-date order | `test/data/game_log/session_folders_test.dart` | lists session folders by date and ignores other entries | green |
| Older session folders can be read once on request | One-digit hour | `test/data/game_log/session_folders_test.dart` | one-digit hour sorts before two-digit hour | green |
| Older session folders can be read once on request | Folder without an application log | `test/data/game_log/session_folder_read_test.dart` | both task logs without application give tasks with no mode | red |
| Older session folders can be read once on request | Folder cannot be opened | `test/data/game_log/session_folder_read_test.dart` | unreadable folder is reported and yields no events | green |
| Older session folders can be read once on request | Malformed record in an older folder | `test/data/game_log/session_folder_read_test.dart` | malformed push record is counted and others are read | green |
| Task attribution uses a complete application snapshot | Live task arrives between file snapshots | `test/data/game_log/session_log_reader_events_test.dart` | live snapshot never publishes a task ahead of its mode evidence | red |
| Task attribution uses a complete application snapshot | Active-folder one-shot snapshot | `test/data/game_log/session_folder_read_test.dart` | active folder snapshot includes all preceding mode evidence | red |
| Task attribution uses a complete application snapshot | Application snapshot cannot be consumed | `test/data/game_log/session_log_reader_events_test.dart`, `test/data/game_log/session_folder_read_test.dart` | short application snapshot defers pending tasks; application read failure preserves pending tasks; incomplete application snapshot yields no task output | red |
| Backend task notifications become task events | Backend finish text disagrees with type | `test/data/game_log/game_log_parsers_test.dart` | backend task state comes from type, not text | red |
| Backend task notifications become task events | Malformed or unattributable backend task body | `test/data/game_log/game_log_parsers_test.dart` | malformed backend tasks are rejected and later records parse | red |
| Backend task notifications become task events | Backend notification of another type | `test/data/game_log/game_log_parsers_test.dart` | backend chat and sale messages give no task or sale events | red |
| Each task message is published once with its mode | Task finished in the menus | `test/application/raid_lifecycle_controller_test.dart` | mode-attributed push finish leaves menus unchanged | red |
| Each task message is published once with its mode | Task message before any mode is logged | `test/application/raid_lifecycle_controller_test.dart` | task observations use only same-folder mode at their own times | red |
| Each task message is published once with its mode | Mode from an earlier folder is not carried | `test/application/raid_lifecycle_controller_test.dart` | task observations use only same-folder mode at their own times | red |
| Each task message is published once with its mode | Unrecognised mode | `test/application/raid_lifecycle_controller_test.dart` | task observations use only same-folder mode at their own times | red |
| Each task message is published once with its mode | Replay after an app restart | `test/application/raid_lifecycle_controller_test.dart` | re-reading a folder republishes task transitions with the same identity | green |
| Each task message is published once with its mode | Push records recover after a mode change | `test/application/raid_lifecycle_controller_test.dart` | task observations use only same-folder mode at their own times | red |
| Each task message is published once with its mode | Only the push copy can trigger a reminder | `test/application/raid_lifecycle_controller_test.dart` | only the later push mirror publishes a failure transition | red |
| Each task message is published once with its mode | Backend failure has no push copy | `test/application/raid_lifecycle_controller_test.dart` | backend-only failure reaches progress but not alert transitions | red |
| Task messages become log-sourced task-state events | Task finished | `test/application/backend_task_progress_test.dart` | seasonal replay restores states without resetting the wipe | red |
| Task messages become log-sourced task-state events | Unknown task ID | `test/application/backend_task_progress_test.dart` | seasonal replay restores states without resetting the wipe | red |
| Task messages become log-sourced task-state events | Identity over budget | `test/application/task_log_progress_controller_test.dart` | over-budget identity is skipped and the rest recorded | green |
| Task messages become log-sourced task-state events | Replay recovers backend-only quest states | `test/application/backend_task_progress_test.dart` | seasonal replay restores states without resetting the wipe | red |
| A message without a known mode is skipped | Message before the mode line | `test/application/backend_task_progress_test.dart` | backend task needs known same-folder mode | red |
| A message without a known mode is skipped | Unrecognised session mode | `test/application/backend_task_progress_test.dart` | backend task needs known same-folder mode | red |
| A message without a known mode is skipped | Mode changes within a folder | `test/application/task_log_progress_controller_test.dart` | mode change within a folder routes messages per mode | green |
| Live task messages are recorded as they are read | Live task start | `test/application/task_log_progress_controller_test.dart` | live task start becomes current state | green |
| Live task messages are recorded as they are read | Store busy or failing | `test/application/task_log_progress_controller_test.dart` | live write failure shown until next success | green |
| Live task messages are recorded as they are read | One conflicting record in a live batch | `test/application/task_log_progress_controller_test.dart` | conflicting live record falls back per event | green |
| Live task messages are recorded as they are read | First upgraded live read finds a prior push event | `test/application/backend_task_progress_test.dart` | upgraded bind and delayed push snapshot preserve legacy event | red |
| A task notification found in both logs is recorded once | Mirrored notification already recorded before the upgrade | `test/application/backend_task_progress_test.dart` | seasonal replay restores states without resetting the wipe | red |
| A task notification found in both logs is recorded once | The initial live push snapshot cannot be read | `test/application/backend_task_progress_test.dart` | upgraded bind and delayed push snapshot preserve legacy event | red |
| A task notification found in both logs is recorded once | Both eligible copies first seen together | `test/application/backend_task_progress_test.dart` | first read of both copies preserves push identity and timestamp | red |
| A task notification found in both logs is recorded once | A copy arrives on a later read or after restart | `test/application/backend_task_progress_test.dart` | mirrors in either arrival order keep the first committed record | red |
| A task notification found in both logs is recorded once | Same quest but different notification | `test/application/backend_task_progress_test.dart` | distinct messages at the same time persist separately | red |
| A task notification found in both logs is recorded once | Mirrored headers straddle a mode change | `test/application/backend_task_progress_test.dart` | late mirror does not create another mode wipe | red |
| A task notification found in both logs is recorded once | Contradictory copies | `test/application/backend_task_progress_test.dart` | a contradictory copy is reported without replacing history | red |
| A task notification found in both logs is recorded once | Same notification replayed into a fresh cycle | `test/application/backend_task_progress_test.dart` | same-mode wipe preserves the selected record with a new cycle ID | red |

## 1. Record the input decision

- [x] 1.1 Verify A1 before Dart edits: compare the report's wrapper against a minimized, redacted investigation example, checking the same-line singleton body and exact shared inner ID. Record the confirmation without saving owner log bodies. If the confirmed shape differs, stop for design drift.
- [x] 1.2 Add the superseding ADR and update the affected architecture entries (C3–C5). Account for the receipt schema and preserve ADR-0030/0044/0045's unaffected decisions. Verify the citations against the design and `openspec validate fix-backend-task-messages --strict`.

A1 evidence: a minimized, redacted investigation pair confirmed a singleton array on one backend header line and the same inner `message._id`, numeric `type` and `templateId` as the push copy, with 6 ms between headers. The type-12 finish says `quest started` in its text. The regression fixtures reproduce the shape with synthetic message and account IDs.

## 2. Read and attribute both task sources

- [ ] 2.1 Write failing parser, live reader, one-shot and lifecycle tests for the new cases in their test-map rows. Show that backend-only records are not published under the old path. Use synthetic identities, temporary directories and explicit `rescan`/snapshot seams, not timing waits.
- [ ] 2.2 Share typed task decoding; carry the message ID and preserve physical record information. Read backend in one-shot scans and defer live backend tasks behind complete attribution evidence; hold on initial selected-push read failure, but never pause raid exits (C1). Cover pending-record reset on backend rewrite, parser rejection reporting and absent push. Re-run the parser, reader, folder and offline audit tests; turn covered rows green.
- [ ] 2.3 Publish per-read attributed task batches separately from public push-only transitions (C6), and migrate the task controller's subscription and test adapters. Prove a backend-only failure does not reach alerts and a later push mirror publishes once with its original physical identity. Run the lifecycle controller, reducer and alert tests; turn covered rows green.

## 3. Record one immutable event per message

- [ ] 3.1 Write red integration cases in `test/application/backend_task_progress_test.dart` using temporary logs and the real ledger, with no installed-app or game state. Cover both arrival orders, real store restart, already-saved push evidence, equal-time distinct IDs, unknown mode, snapshot failure, contradictory reuse and same-mode new wipe. Seed a Seasonal cycle with an exact legacy push event and a newer finish, then replay backend-only Hot Wheels type 12, Swift Retribution type 10 and failures including an older failure of the finished task. Check state, history, unchanged cycle and second-replay revision.
- [ ] 3.2 Implement receipt lookup and atomic append using the existing immutable event writer; add the additive SQLite migration and generated schema/test snapshots. Use one grouping rule for live and replay; choose eligible push when both first appear, but keep the first committed record's time, ID and mode afterward (C2). Keep wipe date/range guards and current conflict isolation. Run the integration, task controller, database progress and migration tests. Verify the migration retains existing history verbatim and a duplicate-only replay leaves revision unchanged. Turn covered rows green.

## 4. Verify the integrated change

- [ ] 4.1 Run the changed behavior and callers' focused checks and `openspec validate fix-backend-task-messages --strict`. Validate release notes with the project checker. Check owner activity before any heavy verification; rely on CI if the gaming check prohibits heavy local work. No live-game verification; the owner checks the quest tree at M11 close.

## Workflow follow-up

- Stop for owner build OK before shipping. Run the independent pre-ship review, then request Codex review and watch for Codex and KintsugiReview; address both.
- After code CI and review pass, archive on the PR branch and validate OpenSpec. Leave the merge to the owner.
