import 'dart:io';

import 'package:blackgrid/data/database.dart';
import 'package:blackgrid/domain/local_progress.dart';
import 'package:blackgrid/domain/local_progress_store.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/quest_test_rig.dart';

const _quest = 'debut';
final _snapshot = questSnapshot(
  tasks: [CatalogTask(id: _quest, name: 'Debut')],
);

Future<void> _mark(QuestTestRig rig, ProgressTaskStatus status) async {
  final notice = await rig.quests.setState(
    _quest,
    status,
    fence: rig.manual.writeFence(),
  );
  expect(notice, isNull);
  await rig.when(() => rig.quests.recordedState(_quest) == status);
}

void main() {
  late Directory directory;
  late File path;
  late QuestTestRig h;

  QuestTestRig open() =>
      QuestTestRig(database: BlackgridDatabase(NativeDatabase(path)));

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'quest-state-persistence-',
    );
    path = File('${directory.path}/progress.sqlite');
    h = open();
    await h.start(_snapshot, attach: true);
  });
  tearDown(() async {
    await h.close();
    await directory.delete(recursive: true);
  });

  test('quest-tree: Survives a restart', () async {
    await _mark(h, ProgressTaskStatus.started);
    final oldScope = h.manual.scope;
    expect(oldScope, isNotNull);
    await h.close();
    h = open();
    await h.start(_snapshot, attach: true);
    expect(h.manual.scope, oldScope);
    expect(h.quests.recordedState(_quest), ProgressTaskStatus.started);
    expect(h.quests.sourceLabel(_quest), 'Set by hand');
  });

  test('quest-tree: Newer log record wins', () async {
    await _mark(h, ProgressTaskStatus.finished);
    h.logState(
      _quest,
      ProgressTaskStatus.failed,
      h.now.add(const Duration(minutes: 2)),
      1,
    );
    await h.when(
      () => h.quests.recordedState(_quest) == ProgressTaskStatus.failed,
    );
    expect(h.quests.sourceLabel(_quest), 'From game logs');
  });

  test('quest-tree: Older log record loses', () async {
    await _mark(h, ProgressTaskStatus.started);
    h.logState(
      _quest,
      ProgressTaskStatus.failed,
      h.now.subtract(const Duration(minutes: 2)),
      1,
    );
    final scope = h.manual.scope!;
    final history = await h.log.enqueueProgress(
      () => h.database.readProgressHistory(scope),
    );
    final stored =
        (history as ProgressSuccess<ProgressHistoryPage>).value.events;
    expect(stored.map((event) => event.source), [
      ProgressSource.manual,
      ProgressSource.log,
    ]);
    await h.close();
    h = open();
    await h.start(_snapshot, attach: true);
    expect(h.quests.recordedState(_quest), ProgressTaskStatus.started);
    expect(h.quests.sourceLabel(_quest), 'Set by hand');
  });
}
