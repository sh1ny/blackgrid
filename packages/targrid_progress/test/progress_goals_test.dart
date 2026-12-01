import 'package:targrid_progress/targrid_progress.dart';
import 'package:test/test.dart';

import 'support/quest_graph_fixture.dart';

void main() {
  test(
    'frozen Lightkeeper flags are unavailable without changing raw goal counts',
    () {
      const collector = '5c51aac186f77432ea65c552';
      const goodTimes = '666314b4d7f171c4c20226c3';
      final progress = PlayerProgress(
        taskStates: const {
          collector: TaskProgressState.finished,
          goodTimes: TaskProgressState.finished,
        },
      );
      // These totals describe the frozen Nov 30 datasets, not current feeds.
      const fixtureSizes = {'regular': 506, 'pve': 502, 'pvp-season': 465};
      for (final fixture in QuestGraphFixture.loadAll()) {
        final catalog = fixture.parseCatalog();
        final mode = ProgressMode.values.singleWhere(
          (mode) => mode.tarkovDevName == fixture.route,
        );
        final goals = countQuestGoalProgress(
          catalog,
          isFinished: (id) => progress.taskStates.containsKey(id),
        );
        expect(goals.lightkeeper, (
          flags: (
            requiredCount: 0,
            notRequiredCount: fixtureSizes[fixture.route]!,
            uncheckedCount: 0,
          ),
          finishedCount: 0,
        ));
        if (mode == ProgressMode.seasonal) {
          // Collector and its 12 prerequisites in the frozen capture.
          expect(goals.kappa.flags.requiredCount, 13);
          expect(goals.kappa.finishedCount, 1);
        }
        final suggestions = QuestGraph(catalog).suggest(mode, progress);
        expect(suggestions, isNotEmpty);
        expect(
          suggestions.map((suggestion) => suggestion.lightkeeper),
          everyElement(QuestGoalMembership.unchecked),
          reason: fixture.route,
        );
      }
    },
  );

  test(
    'counts recorded finishes and source membership in each frozen mode',
    () {
      for (final fixture in QuestGraphFixture.loadAll()) {
        final done = {
          for (final (index, id) in fixture.tasks.keys.indexed)
            if (index % 3 == 0) id,
          'not-in-catalog',
        };
        final goals = countQuestGoalProgress(
          fixture.parseCatalog(),
          isFinished: done.contains,
        );
        for (final (key, goal) in [
          ('kappaRequired', goals.kappa),
          ('lightkeeperRequired', goals.lightkeeper),
        ]) {
          final required = fixture.tasks.entries.where(
            (entry) => entry.value[key] == true,
          );
          expect(
            goal.flags.requiredCount,
            required.length,
            reason: fixture.route,
          );
          expect(
            goal.flags.uncheckedCount,
            fixture.tasks.values.where((task) => task[key] is! bool).length,
            reason: fixture.route,
          );
          expect(
            goal.finishedCount,
            required.where((entry) => done.contains(entry.key)).length,
            reason: fixture.route,
          );
        }
      }
    },
  );

  test('finished unchecked quests and failed required quests do not count', () {
    final catalog = ProgressCatalog(
      tasks: [
        CatalogTask(id: 'a', name: 'A', lightkeeperRequired: true),
        CatalogTask(
          id: 'b',
          name: 'B',
          kappaRequired: false,
          lightkeeperRequired: false,
        ),
        CatalogTask(id: 'c', name: 'C', kappaRequired: true),
      ],
      stations: const [],
    );
    const states = {
      'a': TaskProgressState.finished,
      'b': TaskProgressState.finished,
      'c': TaskProgressState.failed,
    };
    final goals = countQuestGoalProgress(
      catalog,
      isFinished: (id) => states[id] == TaskProgressState.finished,
    );
    expect(goals.kappa, (
      flags: (requiredCount: 1, notRequiredCount: 1, uncheckedCount: 1),
      finishedCount: 0,
    ));
    expect(goals.lightkeeper, (
      flags: (requiredCount: 1, notRequiredCount: 1, uncheckedCount: 1),
      finishedCount: 1,
    ));
  });

  test('absent progress leaves only the finished counts unknown', () {
    final catalog = ProgressCatalog(
      tasks: [CatalogTask(id: 'a', name: 'A', kappaRequired: true)],
      stations: const [],
    );
    final unavailable = countQuestGoalProgress(catalog, isFinished: null);
    final empty = countQuestGoalProgress(catalog, isFinished: (_) => false);
    expect(unavailable.kappa.flags, empty.kappa.flags);
    expect(unavailable.lightkeeper.flags, empty.lightkeeper.flags);
    expect(unavailable.kappa.finishedCount, isNull);
    expect(unavailable.lightkeeper.finishedCount, isNull);
    expect(empty.kappa.finishedCount, 0);
  });

  final trader = CatalogTraderLevels(
    id: 'fence',
    name: 'Fence',
    levels: [0, 1, 3],
    levelRequirements: const {
      1: (playerLevel: 15, standing: 0.2, commerce: 100),
      3: (playerLevel: 30, standing: 0.7, commerce: 0),
    },
  );

  test('only reports the next listed level\'s requirements', () {
    expect(traderLoyaltyProgress(trader, 0), (
      currentLevel: 0,
      next: (level: 1, playerLevel: 15, uncheckedStanding: 0.2),
    ));
    expect(traderLoyaltyProgress(trader, 1), (
      currentLevel: 1,
      next: (level: 3, playerLevel: 30, uncheckedStanding: 0.7),
    ));
  });

  test('does not guess an unset or unlisted current rank', () {
    for (final unconfirmed in [null, 2, 4]) {
      expect(traderLoyaltyProgress(trader, unconfirmed), (
        currentLevel: null,
        next: null,
      ));
    }
  });

  test('highest rank has no next target', () {
    expect(traderLoyaltyProgress(trader, 3), (currentLevel: 3, next: null));
  });

  test('standing stays unchecked with known zero or an unknown threshold', () {
    final trader = CatalogTraderLevels(
      id: 'trader',
      name: 'Trader',
      levels: [1, 2, 3],
      levelRequirements: const {
        2: (playerLevel: null, standing: 0.0, commerce: 0),
      },
    );
    expect(traderLoyaltyProgress(trader, 1).next, (
      level: 2,
      playerLevel: null,
      uncheckedStanding: 0.0,
    ));
    expect(traderLoyaltyProgress(trader, 2).next, (
      level: 3,
      playerLevel: null,
      uncheckedStanding: null,
    ));
  });
}
