import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:targrid/application/catalog_controller.dart';
import 'package:targrid/data/catalog_client.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/data/quest_corrections.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:test/test.dart';

import '../fixtures/m1/catalog/fixture.dart';
import '../support/quest_corrections_fixture.dart';

const _local = 'local-quest:fixture-buttons';

Map<String, Object?> _missing({String mode = 'pvp', String? catalogId}) => {
  'mode': mode,
  'key': _local,
  'gameVersion': '0.0.0-fixture',
  'observedOn': '2000-01-01',
  'kind': 'missing',
  'title': 'FIXTURE ONLY: Count buttons',
  'traderId': 'trader-a',
  'catalogId': ?catalogId,
};

Map<String, Object?> _patch(int level) => {
  'mode': 'pvp',
  'key': 'local-quest:fixture-patch-buttons',
  'gameVersion': '0.0.0-fixture',
  'observedOn': '2000-01-01',
  'kind': 'patch',
  'catalogId': 'task-a',
  'facts': {'minPlayerLevel': level},
};

class _HeldLoad extends BlackgridDatabase {
  _HeldLoad() : super(NativeDatabase.memory());

  final result = Completer<CatalogSnapshot?>();
  final entered = Completer<void>();

  @override
  Future<CatalogSnapshot?> loadCatalog(GameMode mode) {
    entered.complete();
    return result.future;
  }
}

CatalogController _controller(
  BlackgridDatabase db,
  Future<QuestCorrectionFile> Function() load, {
  List<String>? requests,
}) {
  final wire = wireFixture();
  final httpClient = MockClient((req) async {
    requests?.add(req.url.path);
    return http.Response(jsonEncode(wire[req.url.pathSegments.last]), 200);
  });
  addTearDown(httpClient.close);
  addTearDown(db.close);
  final controller = CatalogController(
    store: db,
    client: CatalogClient(client: httpClient, clock: () => fixtureNow),
    clock: () => fixtureNow,
    loadQuestCorrections: load,
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  test('mode correction does not change catalog requests', () async {
    final db = BlackgridDatabase(NativeDatabase.memory());
    final requests = <String>[];
    var bundleReads = 0;
    final controller = _controller(db, () async {
      bundleReads++;
      return questCorrectionsFixture(corrections: [_missing(mode: 'pve')]);
    }, requests: requests);
    for (final mode in [GameMode.pve, GameMode.pvp]) {
      await controller.setMode(mode);
      await controller.refresh();
      expect(
        controller.questCatalog!.tasksById.containsKey(_local),
        mode == GameMode.pve,
      );
    }
    expect(bundleReads, 1);
    expect(
      requests,
      unorderedEquals([
        for (final route in ['pve', 'regular'])
          for (final key in [
            'items',
            'traders',
            'tasks',
            'hideout',
            'crafts',
            'barters',
            'items_en',
            'traders_en',
            'tasks_en',
            'hideout_en',
          ])
            '/$route/$key',
      ]),
    );
  });

  group('bad or unreadable corrections leave the upstream catalog usable', () {
    final inputs = <String, Future<QuestCorrectionFile> Function()>{
      'unsupported version': () async =>
          QuestCorrectionFile.decode(utf8.encode('{"formatVersion": 99}')),
      'invalid date': () async => questCorrectionsFixture(
        corrections: [
          {..._missing(), 'observedOn': '2001-02-29'},
        ],
      ),
      'unreadable asset': () async =>
          throw const FormatException('Could not read the bundle.'),
    };
    for (final MapEntry(key: name, value: load) in inputs.entries) {
      test(name, () async {
        final db = BlackgridDatabase(NativeDatabase.memory());
        final upstream = fixtureCatalog();
        await db.commitCatalog(upstream);
        final controller = _controller(db, load);
        await controller.setMode(GameMode.pvp);
        expect(controller.status, CatalogStatus.stale);
        expect(
          controller.questCatalog,
          same(controller.snapshot!.progressCatalog),
        );
        expect(
          controller.questCorrectionDiagnostics.single,
          contains('not applied'),
        );
        await controller.refresh();
        expect(controller.status, CatalogStatus.current);
        expect(controller.error, isNull);
        expect(
          controller.questCatalog,
          same(controller.snapshot!.progressCatalog),
        );
        expect(
          controller.questCorrectionDiagnostics.single,
          contains('not applied'),
        );
      });
    }
  });

  test(
    'corrected quest replaces the visible row but not the source snapshot',
    () async {
      final db = BlackgridDatabase(NativeDatabase.memory());
      final upstream = fixtureCatalog();
      await db.commitCatalog(upstream);
      final controller = _controller(
        db,
        () async => questCorrectionsFixture(corrections: [_patch(7)]),
      );
      await controller.setMode(GameMode.pvp);
      await controller.refresh();

      final patched = controller.questCatalog!.tasks
          .where((task) => task.id == 'task-a')
          .single;
      final original =
          controller.snapshot!.progressCatalog!.tasksById['task-a']!;
      final stored = (await db.loadCatalog(GameMode.pvp))!;
      expect(patched.minPlayerLevel, 7);
      expect(patched.name, original.name);
      expect(
        patched.objectives.map((objective) => objective.id),
        original.objectives.map((objective) => objective.id),
      );
      expect(
        stored.progressCatalog!.tasksById['task-a']!.minPlayerLevel,
        original.minPlayerLevel,
      );
      expect(original.minPlayerLevel, isNot(7));
      expect(stored.toJson(), controller.snapshot!.toJson());
      expect(
        stored.requirements.map((requirement) => requirement.toJson()),
        upstream.requirements.map((requirement) => requirement.toJson()),
      );
    },
  );

  test('a missing quest appears once in both cached and fresh views', () async {
    final db = BlackgridDatabase(NativeDatabase.memory());
    await db.commitCatalog(fixtureCatalog());
    final controller = _controller(
      db,
      () async => questCorrectionsFixture(corrections: [_missing()]),
    );
    await controller.setMode(GameMode.pvp);
    expect(controller.status, CatalogStatus.stale);
    expect(
      controller.questCatalog!.tasks
          .where((task) => task.id == _local)
          .single
          .prerequisites,
      isNull,
    );
    await controller.refresh();
    expect(controller.status, CatalogStatus.current);
    expect(
      controller.questCatalog!.tasks
          .where((task) => task.id == _local)
          .single
          .prerequisites,
      isNull,
    );
    expect(controller.snapshot!.progressCatalog!.tasksById[_local], isNull);
  });

  test(
    'missing task catalog does not publish a partial correction-only view',
    () async {
      final db = BlackgridDatabase(NativeDatabase.memory());
      await db.commitCatalog(decisionCatalog());
      final controller = _controller(
        db,
        () async => questCorrectionsFixture(corrections: [_missing()]),
      );
      await controller.setMode(GameMode.pvp);
      expect(controller.snapshot!.items['item-a'], isNotNull);
      expect(controller.questCatalog, isNull);
      expect(
        controller.questAliasesForMode(GameMode.pvp).forId(_local),
        isNull,
      );
      expect(
        controller.questCorrectionDiagnostics.single,
        contains('quest data is unavailable'),
      );
    },
  );

  test(
    'a superseded cache cannot overwrite a refreshed quest identity',
    () async {
      final db = _HeldLoad();
      final controller = _controller(
        db,
        () async => questCorrectionsFixture(
          corrections: [_missing(catalogId: 'task-a')],
        ),
      );
      final cache = controller.setMode(GameMode.pvp);
      await db.entered.future;
      await controller.refresh();
      db.result.complete(decisionCatalog());
      await cache;
      expect(controller.status, CatalogStatus.current);
      expect(controller.questCatalog!.tasksById[_local], isNull);
      expect(
        controller.questAliasesForMode(GameMode.pvp).forId(_local)?.officialId,
        'task-a',
      );
    },
  );
}
