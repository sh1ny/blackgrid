import 'dart:async';

import 'package:blackgrid/application/quest_tree_controller.dart';
import 'package:blackgrid/domain/catalog.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/quest_test_rig.dart';

final _therapist = CatalogTraderLevels(id: 'therapist', name: 'Therapist');
final _mechanic = CatalogTraderLevels(id: 'mechanic', name: 'Mechanic');
final _empty = CatalogTraderLevels(id: 'empty', name: 'Empty');
final _marker = CatalogItem(
  id: 'marker',
  name: 'MS2000 marker',
  shortName: 'MS2000',
  normalizedName: 'ms2000-marker',
);
const _oneMarker = CatalogItemReward(itemId: 'marker', quantity: 1);
const _twoMarkers = CatalogItemReward(itemId: 'marker', quantity: 2);
const _unknownMarker = CatalogItemReward(itemId: 'marker');

CatalogTask _quest(
  String id,
  String? trader, {
  String? name,
  List<String> parents = const [],
  List<CatalogItemReward>? start = const [],
  List<CatalogItemReward>? finish = const [],
}) => CatalogTask(
  id: id,
  traderId: trader,
  name: name ?? id,
  prerequisites: [
    for (final id in parents)
      TaskPrerequisite(taskId: id, statuses: [TaskStatus.complete]),
  ],
  startItemRewards: start,
  finishItemRewards: finish,
);

CatalogSnapshot _mixed({GameMode mode = GameMode.pvp}) => questSnapshot(
  mode: mode,
  traders: [_therapist, _empty, _mechanic],
  items: [_marker],
  tasks: [
    _quest(
      'quality',
      'therapist',
      name: 'Quality Standard',
      finish: [_oneMarker],
    ),
    _quest('airmail', 'mechanic', name: 'Airmail', parents: ['quality']),
    _quest('unlisted', 'unlisted', name: 'A hidden job', finish: [_twoMarkers]),
    _quest('unowned', null, parents: ['unlisted']),
  ],
);

void main() {
  late QuestTestRig h;
  setUp(() => h = QuestTestRig());
  tearDown(() => h.close());

  test('quest-tree: Default trader on first show', () async {
    await h.start(_mixed());
    final q = h.quests;
    expect(q.traders.map((t) => (t.name, t.questCount)), [
      ('Therapist', 1),
      ('Mechanic', 1),
      ('Other', 2),
    ]);
    expect(q.currentTrader?.name, 'Therapist');
    expect(q.view!.localIds, ['quality']);
  });

  test('quest-tree: Quest with no trader', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.switchTrader(null);
    expect(q.currentTrader?.name, 'Other');
    expect(q.view!.localIds, ['unlisted', 'unowned']);
    expect(q.view!.externalIds, isEmpty);
    expect(q.view!.edges.map((e) => (e.from, e.to)), [('unlisted', 'unowned')]);
    expect(q.traders.fold(0, (total, trader) => total + trader.questCount), 4);
    await h.refresh(
      questSnapshot(
        tasks: [_quest('quality', 'therapist'), _quest('unowned', null)],
      ),
    );
    expect(q.traders.map((t) => t.name), ['Other']);
    expect(q.view!.localIds, ['quality', 'unowned']);
  });

  test('quest-tree: Search reaches an Other quest', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.chooseQuest(q.search('HIDDEN JOB').quests.single.id);
    expect(q.currentTrader?.name, 'Other');
    expect(q.selectedId, 'unlisted');
    expect(q.view!.contains('unlisted'), isTrue);
    expect(q.scrollRequest?.questId, 'unlisted');
  });

  test('quest-tree: Current trader missing after a mode change', () async {
    await h.start(_mixed());
    h.quests.chooseQuest('airmail');
    h.quests.chooseReward('marker');
    await h.start(
      questSnapshot(
        mode: GameMode.pve,
        traders: [_therapist],
        tasks: [_quest('quality', 'therapist')],
      ),
    );
    expect(h.quests.currentTrader?.id, 'therapist');
    expect(h.quests.selectedId, isNull);
    expect(h.quests.focusedId, isNull);
    expect(h.quests.rewardItemId, isNull);
  });

  test('quest-tree: Mode round trip', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.chooseQuest('airmail');
    q.focusQuest('quality');
    q.chooseReward('marker');
    await h.start(_mixed(mode: GameMode.pve));
    q.chooseQuest('unlisted');
    expect(q.rewardItemId, isNull);
    await h.use(GameMode.pvp);
    expect(q.currentTrader?.id, 'mechanic');
    expect(q.selectedId, 'airmail');
    expect(q.focusedId, 'quality');
    expect(q.rewardItemId, 'marker');
    await h.use(GameMode.pve);
    expect(q.currentTrader?.name, 'Other');
    expect(q.selectedId, 'unlisted');
  });

  test('trader switch, owning trader, selection clear and filter clear keep their own state', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.chooseQuest('quality');
    q.chooseReward('marker');
    q.switchTrader('mechanic');
    expect(q.selectedId, 'quality');
    expect(q.focusedId, 'quality');
    expect(q.view!.isExternal('quality'), isTrue);
    expect(q.matchCount('mechanic'), 0);
    expect(q.scrollRequest, isNull);
    q.openQuest('quality');
    expect(q.currentTrader?.id, 'therapist');
    expect(q.rewardItemId, 'marker');
    expect(q.scrollRequest?.questId, 'quality');
    q.selectQuest(null);
    expect(q.focusedId, 'quality');
    expect(q.rewardItemId, 'marker');
    q.selectQuest('quality');
    q.clearRewardFilter();
    expect(q.selectedId, 'quality');
    q.switchTrader(null);
    expect(q.selectedId, isNull);
    expect(q.focusedId, isNull);
  });

  test('a wipe switch keeps the trader, selection, focus and filter', () async {
    await h.start(_mixed(), attach: true);
    final q = h.quests;
    q.chooseQuest('airmail');
    q.focusQuest('quality');
    q.chooseReward('marker');
    final original = h.manual.writeScope;
    final view = q.view;
    await h.newWipe();
    expect(h.manual.writeScope, isNot(original));
    expect(q.view, same(view));
    expect(q.selectedId, 'airmail');
    expect(q.focusedId, 'quality');
    expect(q.rewardItemId, 'marker');
  });

  test(
    'a missing catalog hides the session state without resetting it',
    () async {
      final snapshot = _mixed();
      await h.start(snapshot);
      h.quests.chooseQuest('airmail');
      h.quests.focusQuest('quality');
      h.quests.chooseReward('marker');
      h.catalogInputs.snapshots.clear();
      await h.use(GameMode.pvp);
      expect(h.quests.areaState, isA<QuestNoData>());
      expect(h.quests.view, isNull);
      expect(h.quests.focusedId, isNull);
      expect(h.quests.selectedId, isNull);
      expect(h.quests.rewardItemId, isNull);
      await h.start(snapshot);
      expect(h.quests.currentTrader?.id, 'mechanic');
      expect(h.quests.selectedId, 'airmail');
      expect(h.quests.focusedId, 'quality');
      expect(h.quests.rewardItemId, 'marker');
    },
  );

  test(
    'a refresh in the same mode retains the old graph until new data arrives',
    () async {
      await h.start(_mixed());
      final old = h.quests.view;
      final result = Completer<CatalogSnapshot>();
      h.catalogInputs.candidate = result.future;
      final refresh = h.catalog.refresh();
      expect(h.quests.areaState, isA<QuestReady>());
      expect(h.quests.view, same(old));
      result.complete(_mixed());
      await refresh;
      expect(h.quests.view, isNot(same(old)));
    },
  );

  test('quest-tree: Selected quest leaves the data', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.chooseQuest('airmail');
    q.chooseReward('marker');
    await h.refresh(
      questSnapshot(
        traders: [_therapist, _mechanic],
        tasks: [
          _quest('airmail', 'therapist'),
          _quest('other-job', 'mechanic'),
        ],
      ),
    );
    expect(q.currentTrader?.id, 'mechanic');
    expect(q.view!.localIds, ['other-job']);
    expect(q.selectedId, isNull);
    expect(q.focusedId, isNull);
    expect(q.unlockPath, isNull);
    expect(q.rewardItemId, isNull);
    await h.refresh(
      questSnapshot(
        traders: [_therapist],
        tasks: [_quest('airmail', 'therapist')],
      ),
    );
    expect(q.currentTrader?.id, 'therapist');
  });

  test('quest-tree: Path through another trader', () async {
    await h.start(
      questSnapshot(
        traders: [_therapist, _mechanic],
        tasks: [
          _quest('a', 'therapist'),
          _quest('b', 'therapist', parents: ['a']),
          _quest('c', 'mechanic', parents: ['b']),
          _quest('d', 'mechanic'),
        ],
      ),
    );
    final q = h.quests;
    q.chooseQuest('c');
    expect(q.unlockPath!.taskIds, ['a', 'b']);
    expect(q.view!.externalIds, ['b']);
    expect(q.view!.contains('a'), isFalse);
    final edge = q.view!.edges.single;
    expect(q.onPath(edge.from) && q.onPath(edge.to), isTrue);
    expect(q.nodeDimmed('d'), isTrue);
  });

  test('quest-tree: Quest result in another trader', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.chooseReward('marker');
    q.chooseQuest(q.search(' Airmail ').quests.single.id);
    expect(q.currentTrader?.name, 'Mechanic');
    expect(q.selectedId, 'airmail');
    expect(q.focusedId, 'airmail');
    expect(q.scrollRequest?.questId, 'airmail');
    expect(q.rewardItemId, isNull);
  });

  test('quest-tree: Item result', () async {
    await h.start(_mixed());
    final q = h.quests;
    final result = q.search('ms2000');
    expect(result.items.single.name, 'MS2000 marker');
    q.chooseReward(result.items.single.id);
    expect(q.rewardItemId, 'marker');
    expect(q.rewardMatches.keys, ['quality', 'unlisted']);
    expect(q.scrollRequest?.firstReward, isTrue);
  });

  test('quest-tree: No match', () async {
    await h.start(_mixed());
    final result = h.quests.search('unknown fixture result');
    expect(result.quests, isEmpty);
    expect(result.items, isEmpty);
    expect(h.quests.selectedId, isNull);
  });

  test('quest-tree: Item that no quest rewards', () async {
    await h.start(
      questSnapshot(items: [_marker], tasks: [_quest('other', null)]),
    );
    expect(h.quests.search('ms2000').items, isEmpty);
  });

  test(
    'the groups are capped separately and the short item name matches',
    () async {
      await h.start(
        questSnapshot(
          items: [
            for (var i = 0; i < 9; i++)
              CatalogItem(
                id: 'i$i',
                name: 'Supply $i',
                shortName: 'shared',
                normalizedName: 'supply-$i',
              ),
          ],
          tasks: [
            for (var i = 0; i < 9; i++)
              _quest(
                'q$i',
                null,
                name: 'Shared quest $i',
                finish: [CatalogItemReward(itemId: 'i$i')],
              ),
          ],
        ),
      );
      final results = h.quests.search('Shared');
      expect(results.quests.map((q) => q.id), [
        for (var i = 0; i < 8; i++) 'q$i',
      ]);
      expect(results.items.map((i) => i.id), [
        for (var i = 0; i < 8; i++) 'i$i',
      ]);
      expect(results.moreQuests, isTrue);
      expect(results.moreItems, isTrue);
      expect(h.quests.search('supply 8').moreItems, isFalse);
    },
  );

  test('quest-tree: Filter across traders', () async {
    const traders = ['therapist', 'mechanic', 'unlisted'];
    await h.start(
      questSnapshot(
        traders: [_therapist, _mechanic],
        items: [_marker],
        tasks: [
          for (var i = 0; i < 10; i++)
            _quest(
              'quest-$i',
              traders[i % traders.length],
              start: [_oneMarker],
              finish: [_twoMarkers],
            ),
        ],
      ),
    );
    final q = h.quests;
    q.chooseReward('marker');
    expect(q.rewardMatches, hasLength(10));
    expect(q.traders.map((t) => q.matchCount(t.id)), [4, 3, 3]);
    expect(q.rewardMatches['quest-0']?.badge, '×3');
    expect(q.rewardMatchesByTrader.keys, ['therapist', 'mechanic', null]);
    expect(q.rewardMatchesByTrader[null]!.map((m) => m.quest.id), [
      'quest-2',
      'quest-5',
      'quest-8',
    ]);
  });

  test('quest-tree: Quantity unknown', () async {
    await h.start(
      questSnapshot(
        traders: [_mechanic],
        items: [_marker],
        tasks: [
          _quest(
            'task',
            'mechanic',
            start: [_oneMarker],
            finish: [_unknownMarker],
          ),
        ],
      ),
    );
    h.quests.chooseReward('marker');
    final match = h.quests.rewardMatches.values.single;
    expect(match.badge, '×?');
    expect(match.grants.map((g) => (g.phase, g.quantity)), [
      (QuestRewardPhase.start, 1),
      (QuestRewardPhase.finish, null),
    ]);
    expect(h.quests.matchCount('mechanic'), 1);
  });

  test('quest-tree: Unknown reward phase', () async {
    await h.start(
      questSnapshot(
        items: [_marker],
        tasks: [
          _quest('unchecked', null, start: null),
          _quest('finish', null, start: null, finish: [_oneMarker]),
        ],
      ),
    );
    h.quests.chooseReward('marker');
    expect(h.quests.rewardMatches.keys, ['finish']);
    expect(
      h.quests.rewardMatches['finish']!.grants.single.phase,
      QuestRewardPhase.finish,
    );
    expect(h.quests.task('finish')!.startItemRewards, isNull);
  });

  test('quest-tree: Clearing the filter', () async {
    await h.start(_mixed());
    final q = h.quests;
    q.switchTrader('mechanic');
    q.chooseReward('marker');
    expect(q.nodeDimmed('airmail'), isTrue);
    expect(q.edgeDimmed(q.view!.edges.single), isTrue);
    q.selectQuest('airmail');
    expect(q.nodeDimmed('airmail'), isFalse);
    expect(q.edgeDimmed(q.view!.edges.single), isFalse);
    q.selectQuest(null);
    expect(q.nodeDimmed('airmail'), isTrue);
    q.clearRewardFilter();
    expect(q.nodeDimmed('airmail'), isFalse);
    expect(q.rewardMatches, isEmpty);
    expect(q.matchCount('therapist'), 0);
  });

  test('quest-tree: No quest data', () async {
    await h.start(questSnapshot());
    expect(h.quests.areaState, isA<QuestNoData>());
    expect(h.quests.traders, isEmpty);
  });

  test('quest-tree: Unknown mode', () {
    expect(h.quests.areaState, isA<QuestNoMode>());
    expect(h.quests.view, isNull);
  });

  test('quest-tree: Loading', () async {
    await h.start(_mixed());
    final held = Completer<CatalogSnapshot?>();
    h.catalogInputs.heldLoad = held.future;
    final read = h.use(GameMode.pve);
    expect(h.quests.areaState, isA<QuestLoading>());
    expect(h.quests.view, isNull);
    held.complete(null);
    await read;
    expect(h.quests.areaState, isA<QuestNoData>());
  });

  test('quest-tree: Catalog with no quests', () async {
    await h.start(questSnapshot(traders: [_therapist], tasks: []));
    expect(h.quests.areaState, isA<QuestNoData>());
    expect(h.quests.traders, isEmpty);
  });

  test(
    'invalid prerequisites stop Quests, and a sound refresh restores it',
    () async {
      await h.start(questSnapshot());
      for (final (tasks, cause) in [
        (
          [
            _quest('cycle', null, parents: ['cycle']),
          ],
          'The prerequisite list loops back on itself.',
        ),
        (
          [_quest('same', null), _quest('same', null)],
          'Two quests share one ID.',
        ),
        (
          [
            _quest('child', null, parents: ['absent']),
          ],
          "A quest needs a quest that isn't in this data.",
        ),
      ]) {
        await h.refresh(questSnapshot(tasks: tasks));
        final invalid = h.quests.areaState as QuestInvalid;
        expect(invalid.cause, cause);
        expect(h.quests.view, isNull);
        expect(h.manual.progressCatalog!.tasks, tasks);
      }
      await h.refresh(_mixed());
      expect(h.quests.areaState, isA<QuestReady>());
      expect(h.quests.view!.localIds, ['quality']);
    },
  );
}
