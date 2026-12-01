import 'package:targrid_progress/targrid_progress.dart';
import 'package:test/test.dart';

import 'support/wire.dart';

Map<String, dynamic> _quest(
  String id, [
  Map<String, dynamic> fields = const {},
]) => taskWire(id, {
  'otherRequirements': <Object?>[],
  'availableDelaySecondsMin': 0,
  'availableDelaySecondsMax': 0,
  ...fields,
});

List<QuestSuggestion> _suggest(
  List<Map<String, dynamic>> quests, {
  PlayerProgress? progress,
}) =>
    QuestGraph(parseWire(tasks: quests))
        .suggest(ProgressMode.regular, progress ?? PlayerProgress());

void main() {
  test(
    'reports cross-trader direct unlocks with statuses and independent flags',
    () {
      final [a, b, _, d] = _suggest([
        _quest('a', {'kappaRequired': true, 'lightkeeperRequired': false}),
        _quest('b', {
          'trader': 'trader-b',
          'taskRequirements': [
            {
              'task': 'a',
              'status': ['complete'],
            },
          ],
        }),
        _quest('c', {
          'taskRequirements': [
            {
              'task': 'a',
              'status': ['failed'],
            },
          ],
        }),
        _quest('d', {
          'lightkeeperRequired': true,
          'taskRequirements': [
            {
              'task': 'b',
              'status': ['complete'],
            },
          ],
        }),
      ]);
      expect(a.directUnlocks.map((edge) => edge.dependentTaskId), ['b', 'c']);
      expect(a.directUnlocks.map((edge) => edge.requirement.statuses), [
        [TaskStatus.complete],
        [TaskStatus.failed],
      ]);
      expect(a.kappa, QuestGoalMembership.required);
      expect(a.lightkeeper, QuestGoalMembership.notRequired);
      expect(b.lightkeeper, QuestGoalMembership.unchecked);
      expect(d.lightkeeper, QuestGoalMembership.required);
      expect(b.finishNow, QuestFinishNow.blocked);
    },
  );

  test('keeps locked and started quests in order, omits terminal tasks', () {
    final suggestions = _suggest(
      [
        _quest('locked', {'minPlayerLevel': 10, 'lightkeeperRequired': true}),
        _quest('finished'),
        _quest('active'),
        _quest('terminal', {'restartable': false}),
      ],
      progress: PlayerProgress(
        level: 5,
        taskStates: {
          'finished': TaskProgressState.finished,
          'active': TaskProgressState.started,
          'terminal': TaskProgressState.failed,
        },
      ),
    );
    expect(suggestions.map((suggestion) => suggestion.task.id), [
      'locked',
      'active',
    ]);
    final [locked, active] = suggestions;
    expect(locked.availability.status, AvailabilityStatus.locked);
    expect(locked.availability.checked, [
      const LevelTooLow(required: 10, actual: 5),
    ]);
    expect(locked.kappa, QuestGoalMembership.unchecked);
    expect(locked.lightkeeper, QuestGoalMembership.required);
    expect(active.availability.started, isTrue);
    expect(() => suggestions.removeLast(), throwsUnsupportedError);
  });

  test(
    'reports known gate readiness for both startable and started quests',
    () {
      final results = _suggest(
        [
          _quest('open'),
          _quest('accepted', {'minPlayerLevel': 50}),
        ],
        progress: PlayerProgress(
          taskStates: {'accepted': TaskProgressState.started},
        ),
      );
      expect(results.map((suggestion) => suggestion.finishNow), [
        QuestFinishNow.finishable,
        QuestFinishNow.finishable,
      ]);
    },
  );

  test('does not call unchecked gates finishable', () {
    final results = _suggest([
      _quest('level', {'minPlayerLevel': 10}),
      _quest('requirements')..remove('traderRequirements'),
      _quest('dialogue', {
        'otherRequirements': [
          {
            'id': 'talk',
            'type': 'dialogue',
            'traders': ['trader-a'],
          },
        ],
      }),
    ]);
    expect(
      results.map((suggestion) => suggestion.finishNow),
      everyElement(QuestFinishNow.unchecked),
    );
    expect(
      results.map((suggestion) => suggestion.availability.unchecked.single),
      [
        const LevelUnset(required: 10),
        const TraderRequirementsUnknown(),
        TraderDialogue(traderIds: ['trader-a']),
      ],
    );
    expect(results.last.availability.status, AvailabilityStatus.locked);
  });

  test('retains both checked and unchecked reasons when blocked', () {
    final suggestion = _suggest([
      _quest('quest', {'minPlayerLevel': 10})..remove('otherRequirements'),
    ], progress: PlayerProgress(level: 5)).single;
    expect(suggestion.finishNow, QuestFinishNow.blocked);
    expect(suggestion.availability.checked, [
      const LevelTooLow(required: 10, actual: 5),
    ]);
    expect(suggestion.availability.unchecked, [
      const OtherRequirementsUnknown(),
    ]);
  });
}
