import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:test/test.dart';

import 'support/quest_graph_fixture.dart';
import 'support/wire.dart';

void main() {
  late List<QuestGraphFixture> fixtures;
  setUpAll(() => fixtures = QuestGraphFixture.loadAll());

  test('a graph cycle leaves reward and flag queries usable', () {
    final catalog = parseWire(
      tasks: [
        taskWire('a', {
          'taskRequirements': [
            {
              'task': 'b',
              'status': ['complete'],
            },
          ],
          'finishRewards': {
            'items': [
              {'item': 'gear', 'count': 2},
            ],
          },
          'kappaRequired': true,
        }),
        taskWire('b', {
          'taskRequirements': [
            {
              'task': 'a',
              'status': ['active'],
            },
          ],
          'lightkeeperRequired': false,
        }),
      ],
    );
    expect(() => QuestGraph(catalog), throwsFormatException);
    expect(
      QuestRewardIndex(catalog).questsRewarding('gear').map((task) => task.id),
      ['a'],
    );
    expect(countQuestGoalFlags(catalog), (
      kappa: (requiredCount: 1, notRequiredCount: 0, uncheckedCount: 1),
      lightkeeper: (requiredCount: 0, notRequiredCount: 1, uncheckedCount: 1),
    ));
  });

  test('finds every rewarding quest for every source item by mode', () {
    for (final fixture in fixtures) {
      final expected = <String, Set<String>>{};
      for (final MapEntry(key: id, value: task) in fixture.tasks.entries) {
        for (final phase in ['startRewards', 'finishRewards']) {
          final reward = task[phase] as Map<String, Object?>?;
          final rows = reward?['items'] as List<Object?>? ?? const [];
          for (final row in rows.cast<Map<String, Object?>>()) {
            final itemId = row['item'] as String;
            (expected[itemId] ??= {}).add(id);
          }
        }
      }
      final index = QuestRewardIndex(fixture.parseCatalog());
      for (final MapEntry(key: itemId, value: questIds) in expected.entries) {
        expect(
          index.questsRewarding(itemId).map((task) => task.id),
          questIds.toList(),
          reason: '${fixture.route}: $itemId',
        );
      }
    }
  });

  test('indexes usable phases and returns each rewarding quest once', () {
    const freeTool = CatalogItemReward(itemId: 'tool');
    const twoTools = CatalogItemReward(itemId: 'tool', quantity: 2);
    final catalog = _catalog([
      CatalogTask(
        id: 'first',
        name: 'Finished reward',
        finishItemRewards: [freeTool, twoTools],
      ),
      CatalogTask(
        id: 'second',
        name: 'Both phases',
        startItemRewards: [twoTools],
        finishItemRewards: [twoTools],
      ),
      CatalogTask(
        id: 'third',
        name: 'Start reward',
        startItemRewards: [freeTool],
      ),
    ]);
    final index = QuestRewardIndex(catalog);
    final rewarding = index.questsRewarding('tool');
    expect(rewarding.map((task) => task.id), ['first', 'second', 'third']);
    expect(index.questsRewarding('other'), isEmpty);
    expect(() => rewarding.removeLast(), throwsUnsupportedError);
  });

  test('both flag totals match the frozen source in each mode', () {
    for (final fixture in fixtures) {
      final flags = countQuestGoalFlags(fixture.parseCatalog());
      expect(
        flags.kappa,
        _sourceCounts(fixture, 'kappaRequired'),
        reason: fixture.route,
      );
      expect(
        flags.lightkeeper,
        _sourceCounts(fixture, 'lightkeeperRequired'),
        reason: fixture.route,
      );
    }
  });

  test('counts true false and unknown independently for each goal', () {
    final catalog = _catalog([
      CatalogTask(id: 'a', name: 'First', lightkeeperRequired: true),
      CatalogTask(id: 'b', name: 'Second', kappaRequired: true),
      CatalogTask(
        id: 'c',
        name: 'Third',
        kappaRequired: true,
        lightkeeperRequired: false,
      ),
      CatalogTask(id: 'd', name: 'Fourth', kappaRequired: false),
    ]);
    final flags = countQuestGoalFlags(catalog);
    expect(flags.kappa, (
      requiredCount: 2,
      notRequiredCount: 1,
      uncheckedCount: 1,
    ));
    expect(flags.lightkeeper, (
      requiredCount: 1,
      notRequiredCount: 1,
      uncheckedCount: 2,
    ));
  });
}

({int requiredCount, int notRequiredCount, int uncheckedCount}) _sourceCounts(
  QuestGraphFixture fixture,
  String key,
) {
  final source = fixture.tasks.values.map((task) => task[key]);
  return (
    requiredCount: source.where((flag) => flag == true).length,
    notRequiredCount: source.where((flag) => flag == false).length,
    uncheckedCount: source.where((flag) => flag is! bool).length,
  );
}

ProgressCatalog _catalog(List<CatalogTask> tasks) =>
    ProgressCatalog(tasks: tasks, stations: const []);
