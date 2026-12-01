import 'dart:async';

import 'package:targrid/application/quest_tree_controller.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/local_progress_store.dart';
import 'package:targrid/domain/quest_state_aliases.dart';
import 'package:targrid/ui/ember/ember_theme.dart';
import 'package:targrid/ui/quests/quest_inspector.dart';
import 'package:targrid/ui/quests/quests_screen.dart';
import 'package:targrid_progress/targrid_progress.dart';
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart'
    show kDoubleTapTimeout, kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/quest_test_rig.dart';

final traders = [
  CatalogTraderLevels(id: 'therapist', name: 'Therapist'),
  CatalogTraderLevels(id: 'mechanic', name: 'Mechanic'),
];

final marker = CatalogItem(
  id: 'marker',
  name: 'MS2000 marker',
  shortName: 'MS2000',
  normalizedName: 'ms2000-marker',
);

CatalogTask quest(
  String id, {
  String? name,
  String? trader = 'therapist',
  List<TaskPrerequisite>? prerequisites = const [],
  List<CatalogItemReward>? start = const [],
  List<CatalogItemReward>? finish = const [],
  bool? kappa,
  bool? lightkeeper,
}) => CatalogTask(
  id: id,
  name: name ?? id,
  traderId: trader,
  prerequisites: prerequisites,
  startItemRewards: start,
  finishItemRewards: finish,
  kappaRequired: kappa,
  lightkeeperRequired: lightkeeper,
);

TaskPrerequisite needs(
  String id, [
  List<TaskStatus>? statuses = const [TaskStatus.complete],
]) => TaskPrerequisite(taskId: id, statuses: statuses);

Finder node(String id) => find.byKey(ValueKey('quest-node-$id'));
Finder glyph(String state) => find.byKey(ValueKey('quest-state-$state'));

Future<void> pumpQuests(
  WidgetTester tester,
  QuestTreeController controller, {
  bool inspector = false,
  VoidCallback? onOpenItemData,
  ValueChanged<String>? onShowDetails,
}) => tester.pumpWidget(
  MaterialApp(
    theme: blackgridTheme(Brightness.dark),
    home: Scaffold(
      body: Row(
        children: [
          Expanded(
            child: QuestsScreen(
              controller: controller,
              onOpenItemData: onOpenItemData ?? () {},
              onShowDetails: onShowDetails ?? (_) {},
            ),
          ),
          if (inspector)
            SizedBox(
              width: 350,
              child: QuestInspector(
                controller: controller,
                onOpenQuest: controller.openQuest,
              ),
            ),
        ],
      ),
    ),
  ),
);

Future<void> rightClick(WidgetTester tester, Finder target) async {
  await tester.tap(target, buttons: kSecondaryMouseButton);
  await tester.pumpAndSettle();
}

Future<void> clickNode(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  // Advance the fake clock past Flutter's double-click arbitration.
  await tester.pump(kDoubleTapTimeout);
  await tester.pump();
}

Future<void> mark(
  QuestTestRig rig,
  String id,
  ProgressTaskStatus? state,
) async {
  final notice = await rig.quests.setState(
    id,
    state,
    fence: rig.manual.writeFence(),
  );
  expect(notice, isNull);
  await rig.when(
    () => rig.quests.projectionCurrent && rig.quests.recordedState(id) == state,
  );
}

/// A real in-memory store with errors injected at the store boundary.
class QuestWidgetDatabase extends BlackgridDatabase {
  QuestWidgetDatabase({super.progressClock}) : super(NativeDatabase.memory());

  ProgressStoreFailure? appendFailure;
  ProgressStoreFailure? readFailure;
  QuestIoGate? nextAppend;
  QuestIoGate? nextRead;
  ProgressStoreFailure? undoFailure;

  @override
  Future<ProgressResult<ProgressAppendResult>> appendProgressEvents(
    ProgressScope scope,
    Iterable<ProgressEvent> events,
  ) async {
    final gate = nextAppend;
    nextAppend = null;
    if (gate != null) await gate.wait();
    final failure = appendFailure;
    appendFailure = null;
    return failure == null
        ? super.appendProgressEvents(scope, events)
        : ProgressFailure(failure);
  }

  @override
  Future<ProgressResult<ProgressCurrentPage>> readProgressCurrent(
    ProgressScope scope, {
    int limit = progressPageLimit,
    ProgressCurrentCursor? cursor,
  }) async {
    final gate = nextRead;
    nextRead = null;
    if (gate != null) await gate.wait();
    final failure = readFailure;
    return failure == null
        ? super.readProgressCurrent(scope, limit: limit, cursor: cursor)
        : ProgressFailure(failure);
  }

  @override
  Future<ProgressResult<ProgressEvent>> undoProgress(
    ProgressScope scope, {
    required String targetEventId,
    required String requestEventId,
    QuestStateAlias? questAlias,
  }) async {
    final failure = undoFailure;
    return failure == null
        ? super.undoProgress(
            scope,
            targetEventId: targetEventId,
            requestEventId: requestEventId,
            questAlias: questAlias,
          )
        : ProgressFailure(failure);
  }
}

/// A one-shot barrier at an exact store operation.
final class QuestIoGate {
  final _entered = Completer<void>.sync();
  final _release = Completer<void>.sync();

  Future<void> get entered => _entered.future;

  Future<void> wait() {
    _entered.complete();
    return _release.future;
  }

  void release() {
    if (!_release.isCompleted) _release.complete();
  }
}
