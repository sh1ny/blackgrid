import 'dart:async';

import 'package:targrid/application/catalog_controller.dart';
import 'package:targrid/application/manual_progress_controller.dart';
import 'package:targrid/application/quest_tree_controller.dart';
import 'package:targrid/application/raid_lifecycle_controller.dart';
import 'package:targrid/application/task_log_progress_controller.dart';
import 'package:targrid/data/catalog_client.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/data/quest_corrections.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/catalog_store.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/raid_lifecycle.dart';
import 'package:targrid_progress/targrid_progress.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Runs the quest view over the real progress queue with offline inputs.
final class QuestTestRig {
  QuestTestRig({BlackgridDatabase? database, this._loadQuestCorrections})
    : database = database ?? BlackgridDatabase(NativeDatabase.memory());

  static const folder = 'log_2026.11.13_10-00-00_1.3.0.0.48484';
  DateTime now = DateTime(2026, 11, 13, 11);
  final BlackgridDatabase database;
  final Future<QuestCorrectionFile> Function()? _loadQuestCorrections;
  final catalogInputs = QuestTestCatalog();
  final modes = ValueNotifier(GameMode.unknown);
  final _lifecycle = _Lifecycle();
  late final catalog = CatalogController(
    store: catalogInputs,
    client: _Client(catalogInputs),
    clock: () => now,
    loadQuestCorrections: _loadQuestCorrections,
  );
  late final log = TaskLogProgressController(
    store: database,
    wipeStore: database,
    lifecycle: _lifecycle,
    logRoot: () => 'unused fixture root',
    folderLister: (_) async => const [],
    clock: () => now = now.add(const Duration(milliseconds: 1)),
    questAliases: catalog.questAliasesForMode,
  );
  late final manual = ManualProgressController(
    access: log,
    catalog: catalog,
    modeChanges: modes,
    effectiveMode: () => modes.value,
    questView: () => catalog.questView,
  );
  late final quests = QuestTreeController(catalog: catalog, progress: manual);

  Future<void> use(GameMode mode) {
    modes.value = mode;
    return catalog.setMode(mode);
  }

  Future<void> start(CatalogSnapshot snapshot, {bool attach = false}) async {
    catalogInputs.snapshots[snapshot.mode] = snapshot;
    await use(snapshot.mode);
    await log.settled;
    if (attach) {
      manual.attach();
      await when(() => manual.projectionCurrent);
    }
  }

  Future<void> refresh(CatalogSnapshot snapshot) {
    catalogInputs.candidate = Future.value(snapshot);
    return catalog.refresh();
  }

  Future<void> newWipe() => log.startNewWipe(modes.value, now);

  void logState(
    String id,
    ProgressTaskStatus status,
    DateTime when,
    int offset,
  ) {
    _lifecycle.events.add([
      TaskTransition(
        LogRecordId(folder, LogFile.pushNotifications, offset),
        when,
        id,
        status,
        modes.value,
      ),
    ]);
  }

  Future<void> when(bool Function() condition) async {
    if (condition()) return;
    final done = Completer<void>();
    void detect() {
      if (!done.isCompleted && condition()) done.complete();
    }

    quests.addListener(detect);
    try {
      await done.future;
    } finally {
      quests.removeListener(detect);
    }
  }

  Future<void> close() async {
    quests.dispose();
    manual.dispose();
    await log.close();
    log.dispose();
    _lifecycle.dispose();
    modes.dispose();
    catalog.dispose();
    await database.close();
  }
}

/// Publishes the exact catalog snapshots supplied by a test.
final class QuestTestCatalog implements CatalogStore {
  final snapshots = <GameMode, CatalogSnapshot>{};
  Future<CatalogSnapshot?>? heldLoad;
  Future<CatalogSnapshot>? candidate;

  @override
  Future<CatalogSnapshot?> loadCatalog(GameMode mode) async {
    final held = heldLoad;
    heldLoad = null;
    if (held != null) return held;
    return snapshots[mode];
  }

  @override
  Future<CatalogSources> loadCatalogSources(GameMode mode) async => const {};

  @override
  Future<void> commitCatalog(
    CatalogSnapshot snapshot, {
    CatalogSources sources = const {},
  }) async {
    snapshots[snapshot.mode] = snapshot;
  }
}

final class _Client extends CatalogClient {
  _Client(this.input)
    : super(
        client: MockClient(
          (_) async => http.Response('Unexpected network request', 500),
        ),
      );
  final QuestTestCatalog input;

  @override
  Future<CatalogDownload> fetch(
    GameMode mode, {
    CatalogSources previous = const {},
  }) async => (
    snapshot: await input.candidate!,
    sources: const <String, CatalogSource>{},
  );
}

final class _Lifecycle extends ChangeNotifier
    implements TaskLogLifecycleSource {
  final events = StreamController<List<TaskTransition>>.broadcast(sync: true);

  @override
  final state = RaidLifecycleState(
    phase: RaidPhase.inMenus,
    currentFolder: QuestTestRig.folder,
  );

  @override
  Stream<List<TaskTransition>> get taskBatches => events.stream;

  @override
  void dispose() {
    unawaited(events.close());
    super.dispose();
  }
}

/// Makes a small mode snapshot from catalog quest facts and item labels.
CatalogSnapshot questSnapshot({
  GameMode mode = GameMode.pvp,
  Iterable<CatalogTask>? tasks,
  Iterable<CatalogTraderLevels>? traders,
  Iterable<CatalogItem> items = const [],
}) => CatalogSnapshot(
  mode: mode,
  revision: 'quest-fixture',
  observedAt: DateTime(2026, 11, 13, 11),
  items: {for (final item in items) item.id: item},
  traders: const {},
  requirements: const [],
  progressCatalog: tasks == null
      ? null
      : ProgressCatalog(tasks: tasks, stations: const [], traders: traders),
);
