import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:targrid/application/raid_lifecycle_controller.dart';
import 'package:targrid/application/task_log_progress_controller.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/data/session_log_reader.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/local_progress_store.dart';
import 'package:targrid/domain/progress_wipe_store.dart';
import 'package:targrid/domain/raid_lifecycle.dart';
import 'package:targrid/domain/task_log_events.dart';

import '../data/support/reopenable_database.dart';
import '../support/offline_log_watch.dart';
import '../support/task_log_records.dart';

const _seasonal = GameMode.seasonal;
const _old = 'log_2026.09.03_19-50-20_1.1.0.1.46911';
const _live = 'log_2026.09.16_19-02-54_1.1.5.0.47426';
const _hotWheels = '673f4e956f1b89c7bc0f56ef';
const _swiftRetribution = '6745fcded0fbbc74ca0f721d';
const _noEvidence = '673f629c5b555b53460cf827';
const _backendTime = '2026-09-16 20:00:00.001';
const _pushTime = '2026-09-16 20:00:00.007';
final _wipeStart = DateTime(2026, 8, 2);

T _value<T>(ProgressResult<T> result) {
  expect(result, isA<ProgressSuccess<T>>());
  return (result as ProgressSuccess<T>).value;
}

String _application(String time, String message) =>
    '$time|1.1.5.0.47426|Info|application|$message\n';

class _Rig {
  _Rig(this.root, this.storage);

  final Directory root;
  final ReopenableDatabase storage;
  late SessionLogReader reader;
  late RaidLifecycleController lifecycle;
  late TaskLogProgressController controller;
  bool _open = false;

  BlackgridDatabase get db => storage.db;

  Future<void> start() async {
    reader = SessionLogReader(pollInterval: const Duration(days: 1));
    lifecycle = RaidLifecycleController(reader);
    controller = TaskLogProgressController(
      store: db,
      wipeStore: db,
      lifecycle: lifecycle,
      logRoot: () => root.path,
    );
    _open = true;
    await reader.bind(root.path);
    await controller.settled;
  }

  Future<void> scan() async {
    await reader.rescan();
    await controller.settled;
  }

  Future<void> stop() async {
    if (!_open) return;
    _open = false;
    await reader.close();
    await controller.close();
    controller.dispose();
    lifecycle.dispose();
  }

  Future<void> restart() async {
    await stop();
    await storage.reopen();
    await start();
  }

  File log(String folder, LogFile kind) => File(
    '${root.path}/$folder/${switch (kind) {
      LogFile.application => 'application',
      LogFile.backend => 'backend',
      LogFile.pushNotifications => 'push-notifications',
    }}_000.log',
  );

  Future<ProgressScope> seedWipe({String? lastFolder}) async {
    final scope = _value(await db.createProgressCycle(_seasonal)).scope;
    await db.replaceProgressWipe(
      ProgressWipe(
        mode: _seasonal,
        cycleId: scope.cycleId,
        startDate: _wipeStart,
        lastFolder: lastFolder,
        updatedAtMs: 1,
      ),
    );
    return scope;
  }

  Future<ProgressEvent> seedPush(
    ProgressScope scope,
    String folder,
    String task,
    DateTime time, {
    int offset = 0,
  }) async {
    final event = taskLogEvent(
      transition: TaskTransition(
        LogRecordId(folder, LogFile.pushNotifications, offset),
        time,
        task,
        ProgressTaskStatus.finished,
        scope.mode,
      ),
      cycleId: scope.cycleId,
      deviceId: _value(await db.progressDeviceId()),
    )!;
    _value(await db.appendProgressEvents(scope, [event]));
    return event;
  }

  ProgressScope get scope => controller.wipes[_seasonal]!.scope;

  Future<List<ProgressEvent>> history(ProgressScope scope) async =>
      _value(await db.readProgressHistory(scope)).events;

  Future<int> revision(ProgressScope scope) async =>
      _value(await db.openProgressCycle(scope)).revision;
}

void main() {
  late _Rig h;

  setUp(() async {
    final root = await Directory.systemTemp.createTemp('targrid-task-logs-');
    final storage = await ReopenableDatabase.open();
    h = _Rig(root, storage);
    addTearDown(() async {
      await h.stop();
      await storage.delete();
      await root.delete(recursive: true);
    });
    await Directory('${root.path}/$_live').create();
    await h
        .log(_live, LogFile.application)
        .writeAsString(
          _application(
                '2026-09-16 19:03:00.000',
                'PrepareSelectedProfileLocally',
              ) +
              _application(
                '2026-09-16 19:03:00.001',
                'Session mode: PvpSeason',
              ),
        );
  });

  test('seasonal replay restores states without resetting the wipe', () async {
    await Directory('${h.root.path}/$_old').create();
    await h
        .log(_old, LogFile.application)
        .writeAsString(
          _application('2026-09-03 19:50:21.000', 'Session mode: PvpSeason'),
        );
    const mirrored = 'mirrored-quest';
    const retainedFinish = 'quest-with-newer-finish';
    const unlisted = 'unlisted-failed-quest';
    final scope = await h.seedWipe(lastFolder: _old);
    final existingMirror = await h.seedPush(
      scope,
      _old,
      mirrored,
      DateTime(2026, 9, 3, 21, 36, 42, 700),
    );
    final newer = await h.seedPush(
      scope,
      _live,
      retainedFinish,
      DateTime(2026, 9, 16, 20, 1),
    );
    await h
        .log(_old, LogFile.pushNotifications)
        .writeAsString(
          pushTask('2026-09-03 21:36:42.700', mirrored, 'msg-mirror', type: 12),
        );
    await h
        .log(_old, LogFile.backend)
        .writeAsString(
          backendTask(
                '2026-09-03 21:29:45.493',
                _hotWheels,
                'msg-finish',
                type: 12,
              ) +
              backendTask(
                '2026-09-03 21:36:42.694',
                mirrored,
                'msg-mirror',
                type: 12,
              ) +
              backendTask(
                '2026-09-03 21:37:00.000',
                unlisted,
                'msg-failure',
                type: 11,
              ) +
              backendTask(
                '2026-09-03 21:38:00.000',
                retainedFinish,
                'older-failure',
                type: 11,
              ) +
              backendTask(
                '2026-09-03 21:39:00.000',
                _swiftRetribution,
                'msg-start',
              ),
        );

    await withoutLogWatcher(h.root, () async {
      await h.start();
      expect(await h.history(scope), [existingMirror, newer]);
      await h.controller.replay(_seasonal, _wipeStart);
      expect(h.scope, scope);
      expect(h.controller.wipes[_seasonal]!.startDate, _wipeStart);
      expect(h.controller.lastResult!.eventsRecorded, 4);
      final events = await h.history(scope);
      expect(events, hasLength(6));
      expect(
        events.where((e) => e.target.id == mirrored).single,
        existingMirror,
      );
      final older = events.singleWhere(
        (e) => e.target.id == retainedFinish && e != newer,
      );
      expect(older.value, const ProgressTaskState(ProgressTaskStatus.failed));
      final winners = {
        for (final event in _value(
          await h.db.readProgressCurrent(scope),
        ).events)
          event.target.id: (event.source, event.value),
      };
      expect(winners, {
        for (final (task, state) in [
          (_hotWheels, ProgressTaskStatus.finished),
          (_swiftRetribution, ProgressTaskStatus.started),
          (unlisted, ProgressTaskStatus.failed),
          (mirrored, ProgressTaskStatus.finished),
          (retainedFinish, ProgressTaskStatus.finished),
        ])
          task: (ProgressSource.log, ProgressTaskState(state)),
      });
      expect(winners[_noEvidence], isNull);
      final revision = await h.revision(scope);
      await h.controller.replay(_seasonal, _wipeStart);
      expect(await h.history(scope), events);
      expect(await h.revision(scope), revision);
      expect(h.controller.lastResult!.eventsRecorded, 0);
      expect(h.controller.lastResult!.conflictingRecords, 0);
    });
  });

  for (final backendFirst in [false, true]) {
    for (final afterRestart in [false, true]) {
      test(
        'mirrors in either arrival order keep the first committed record '
        '(${backendFirst ? 'backend' : 'push'} first, restart: $afterRestart)',
        () async {
          final backend = h.log(_live, LogFile.backend);
          final push = h.log(_live, LogFile.pushNotifications);
          final backendCopy = backendTask(
            _backendTime,
            'quest',
            'mirror',
            type: 12,
          );
          final pushCopy = pushTask(_pushTime, 'quest', 'mirror', type: 12);
          await (backendFirst ? backend : push).writeAsString(
            backendFirst ? backendCopy : pushCopy,
          );
          await withoutLogWatcher(h.root, () async {
            await h.start();
            final scope = h.scope;
            final first = (await h.history(scope)).single;
            final revision = await h.revision(scope);
            expect(
              first.occurredAtMs,
              DateTime.parse(backendFirst ? _backendTime : _pushTime)
                  .millisecondsSinceEpoch,
            );
            if (afterRestart) await h.restart();
            await (backendFirst ? push : backend).writeAsString(
              backendFirst ? pushCopy : backendCopy,
            );
            await h.scan();
            expect(await h.history(scope), [first]);
            expect(await h.revision(scope), revision);
            expect(h.controller.error, isNull);
          });
        },
      );
    }
  }

  test(
    'first read of both copies preserves push identity and timestamp',
    () async {
      await h
          .log(_live, LogFile.backend)
          .writeAsString(backendTask(_backendTime, 'quest', 'mirror'));
      await h
          .log(_live, LogFile.pushNotifications)
          .writeAsString(pushTask(_pushTime, 'quest', 'mirror'));
      await withoutLogWatcher(h.root, () async {
        await h.start();
        final event = (await h.history(h.scope)).single;
        expect(
          event.eventId,
          'log1|${h.scope.cycleId}|$_live|pushNotifications|0',
        );
        expect(
          event.occurredAtMs,
          DateTime.parse(_pushTime).millisecondsSinceEpoch,
        );
      });
    },
  );

  for (final lockPush in [false, true]) {
    test(
      'upgraded bind and delayed push snapshot preserve legacy event (lock: $lockPush)',
      () async {
        final scope = await h.seedWipe();
        final existing = await h.seedPush(
          scope,
          _live,
          'quest',
          DateTime.parse(_pushTime),
        );
        final revision = await h.revision(scope);
        await h
            .log(_live, LogFile.backend)
            .writeAsString(
              backendTask(_backendTime, 'quest', 'mirror', type: 12),
            );
        await h
            .log(_live, LogFile.pushNotifications)
            .writeAsString(pushTask(_pushTime, 'quest', 'mirror', type: 12));
        var locked = lockPush;
        await withoutLogWatcher(
          h.root,
          () async {
            await h.start();
            expect(await h.history(scope), [existing]);
            if (lockPush) {
              expect(
                h.reader.state.raidLogsMessage,
                contains('could not be read'),
              );
              locked = false;
              await h.scan();
              expect(h.reader.state.raidLogsMessage, isNull);
              expect(await h.history(scope), [existing]);
            }
            expect(await h.revision(scope), revision);
          },
          fails: (file) =>
              locked && file.path.endsWith('push-notifications_000.log'),
        );
      },
    );
  }

  test('distinct messages at the same time persist separately', () async {
    await h
        .log(_live, LogFile.backend)
        .writeAsString(
          backendTask(_backendTime, 'quest', 'message-a') +
              backendTask(_backendTime, 'quest', 'message-b'),
        );
    await withoutLogWatcher(h.root, () async {
      await h.start();
      expect((await h.history(h.scope)).map((e) => e.target.id), [
        'quest',
        'quest',
      ]);
    });
  });

  test('backend task needs known same-folder mode', () async {
    final app = h.log(_live, LogFile.application);
    await app.writeAsString(
      _application('2026-09-16 19:03:00.000', 'PrepareSelectedProfileLocally') +
          _application('2026-09-16 19:03:03.000', 'Session mode: UnknownMode') +
          _application('2026-09-16 19:03:05.000', 'Session mode: PvpSeason'),
    );
    await h
        .log(_live, LogFile.backend)
        .writeAsString(
          backendTask(
                '2026-09-16 19:03:02.000',
                'before',
                'before-mode',
                type: 12,
              ) +
              backendTask(
                '2026-09-16 19:03:04.000',
                'unknown',
                'unknown-mode',
              ) +
              backendTask('2026-09-16 19:03:06.000', 'known', 'known-mode'),
        );
    await withoutLogWatcher(h.root, () async {
      await h.start();
      expect(h.controller.wipes.keys, [_seasonal]);
      expect((await h.history(h.scope)).single.target.id, 'known');
      expect(h.controller.error, contains('2 no mode'));
      await h.controller.replay(_seasonal, DateTime(2026, 9, 16));
      expect(h.controller.lastResult!.skippedNoMode, 2);
      expect(h.controller.lastResult!.eventsRecorded, 0);
    });
  });

  test('late mirror does not create another mode wipe', () async {
    final app = h.log(_live, LogFile.application);
    final push = h.log(_live, LogFile.pushNotifications);
    await h
        .log(_live, LogFile.backend)
        .writeAsString(backendTask(_backendTime, 'quest', 'mirror'));
    await withoutLogWatcher(h.root, () async {
      await h.start();
      final first = (await h.history(h.scope)).single;
      await app.writeAsString(
        _application('2026-09-16 20:00:00.005', 'Session mode: Pve'),
        mode: FileMode.append,
      );
      await push.writeAsString(pushTask(_pushTime, 'quest', 'mirror'));
      await h.scan();
      expect(h.controller.wipes.keys, [_seasonal]);
      expect(await h.history(h.scope), [first]);
    });
  });

  test('receipt write failure rolls back the progress event', () async {
    final scope = await h.seedWipe();
    final revision = await h.revision(scope);
    await h.storage.abortNextInsert('progress_task_receipts');
    await h
        .log(_live, LogFile.backend)
        .writeAsString(backendTask(_backendTime, 'quest', 'atomic'));
    await withoutLogWatcher(h.root, () async {
      await h.start();
      expect(await h.history(scope), isEmpty);
      expect(await h.revision(scope), revision);
      expect(h.controller.error, contains('could not be saved'));
      await h.restart();
      expect((await h.history(scope)).single.target.id, 'quest');
    });
  });

  test('a contradictory copy is reported without replacing history', () async {
    final push = h.log(_live, LogFile.pushNotifications);
    await h
        .log(_live, LogFile.backend)
        .writeAsString(backendTask(_backendTime, 'quest', 'mirror'));
    await withoutLogWatcher(h.root, () async {
      await h.start();
      final first = (await h.history(h.scope)).single;
      await push.writeAsString(
        pushTask(_pushTime, 'quest', 'mirror', type: 12),
      );
      await h.scan();
      expect(await h.history(h.scope), [first]);
      expect(h.controller.error, contains('1 conflicting records'));
    });
  });

  test(
    'same-mode wipe preserves the selected record with a new cycle ID',
    () async {
      final push = h.log(_live, LogFile.pushNotifications);
      await h
          .log(_live, LogFile.backend)
          .writeAsString(backendTask(_backendTime, 'quest', 'mirror'));
      await withoutLogWatcher(h.root, () async {
        await h.start();
        final old = h.scope;
        final first = (await h.history(old)).single;
        await push.writeAsString(pushTask(_pushTime, 'quest', 'mirror'));
        await h.controller.startNewWipe(_seasonal, DateTime(2026, 9, 16));
        expect(h.scope, isNot(old));
        final next = (await h.history(h.scope)).single;
        expect(next.eventId, 'log1|${h.scope.cycleId}|$_live|backend|0');
        expect(next.occurredAtMs, first.occurredAtMs);
        expect(await h.history(old), [first]);
      });
    },
  );
}
