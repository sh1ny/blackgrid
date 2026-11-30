import 'package:targrid_progress/targrid_progress.dart';
import 'package:test/test.dart';

import 'support/wire.dart';

const _trader = 'trader-a';

Map<String, dynamic> _seasonQuest(
  String id, [
  Map<String, dynamic> fields = const {},
]) => taskWire(id, {
  'minPlayerLevel': 0,
  'availableDelaySecondsMin': 0,
  'availableDelaySecondsMax': 0,
  'otherRequirements': <Object?>[],
  ...fields,
});

Map<String, dynamic> _conflict(String peer) => {
  'id': 'conflict-$peer',
  'type': 'taskStatus',
  'task': peer,
  'status': ['complete'],
};

Map<String, TaskAvailability> _evaluate(
  List<Map<String, dynamic>> quests, {
  Map<String, int> loyalty = const {},
  Map<String, TaskProgressState> states = const {},
}) => {
  for (final result in evaluateTasks(
    parseWire(tasks: quests),
    ProgressMode.seasonal,
    PlayerProgress(traderLoyalty: loyalty, taskStates: states),
  ))
    result.taskId: result,
};

void main() {
  test('zero level does not bypass trader loyalty', () {
    final quests = [
      _seasonQuest('trade', {
        'traderRequirements': [
          {
            'id': 'loyalty',
            'trader': _trader,
            'requirementType': 'level',
            'compareMethod': '>=',
            'value': 2,
          },
        ],
      }),
    ];
    final unset = _evaluate(quests)['trade']!;
    expect(unset.status, AvailabilityStatus.locked);
    expect(unset.checked, isEmpty);
    expect(unset.unchecked, [
      const LoyaltyUnset(
        traderId: _trader,
        comparison: Comparison.atLeast,
        required: 2,
      ),
    ]);
    final low = _evaluate(quests, loyalty: {_trader: 1})['trade']!;
    expect(low.status, AvailabilityStatus.locked);
    expect(low.checked, [
      const LoyaltyTooLow(
        traderId: _trader,
        comparison: Comparison.atLeast,
        required: 2,
        actual: 1,
      ),
    ]);
    final met = _evaluate(quests, loyalty: {_trader: 2})['trade']!;
    expect(met.status, AvailabilityStatus.available);
    expect(met.unchecked, isEmpty);
  });

  test('zero and empty requirements are distinct from missing facts', () {
    final results = _evaluate([
      _seasonQuest('open'),
      _seasonQuest('unknown')
        ..remove('minPlayerLevel')
        ..remove('traderRequirements')
        ..remove('otherRequirements')
        ..remove('taskRequirements')
        ..remove('failConditions'),
    ]);
    expect(results['open']!.status, AvailabilityStatus.available);
    expect(results['open']!.unchecked, isEmpty);
    expect(results['unknown']!.unchecked, [
      const LevelRequirementUnknown(),
      const TraderRequirementsUnknown(),
      const PrerequisitesUnknown(),
      const AlternativesUnknown(),
      const OtherRequirementsUnknown(),
    ]);
  });

  test('restartable failure restores the dialogue lock', () {
    final quests = [
      _seasonQuest('talk', {
        'restartable': true,
        'otherRequirements': [
          {
            'id': 'talk-gate',
            'type': 'dialogue',
            'traders': [_trader],
          },
        ],
      }),
    ];
    final result = _evaluate(
      quests,
      states: {'talk': TaskProgressState.failed},
    )['talk']!;
    expect(result.status, AvailabilityStatus.locked);
    expect(result.started, isFalse);
    expect(result.checked, isEmpty);
    expect(result.unchecked, [
      TraderDialogue(traderIds: [_trader]),
    ]);
  });

  test('accepting one level-zero choice closes its direct peers', () {
    final quests = [
      for (final id in ['a', 'b', 'c'])
        _seasonQuest(id, {
          'failConditions': [
            for (final peer in ['a', 'b', 'c'])
              if (peer != id) _conflict(peer),
          ],
        }),
      _seasonQuest('unrelated'),
    ];
    final before = _evaluate(quests);
    expect(
      before.values.map((r) => r.status),
      everyElement(AvailabilityStatus.available),
    );
    final after = _evaluate(quests, states: {'a': TaskProgressState.started});
    expect(after['a']!.started, isTrue);
    for (final id in ['b', 'c']) {
      final peer = after[id]!;
      expect(peer.status, AvailabilityStatus.locked);
      expect(peer.checked, [const AlternativeAccepted(taskId: 'a')]);
    }
    expect(after['unrelated']!.status, AvailabilityStatus.available);
    final bothStarted = _evaluate(
      quests,
      states: {'a': TaskProgressState.started, 'b': TaskProgressState.started},
    );
    expect(bothStarted['b']!.status, AvailabilityStatus.available);
    expect(bothStarted['b']!.started, isTrue);
  });

  test('reciprocal choices do not close quests through a third quest', () {
    final results = _evaluate(
      [
        _seasonQuest('a', {
          'failConditions': [_conflict('b')],
        }),
        _seasonQuest('b', {
          'failConditions': [_conflict('a'), _conflict('c')],
        }),
        _seasonQuest('c', {
          'failConditions': [_conflict('b')],
        }),
      ],
      states: {'c': TaskProgressState.started},
    );
    expect(results['b']!.status, AvailabilityStatus.locked);
    expect(results['b']!.checked, [const AlternativeAccepted(taskId: 'c')]);
    expect(results['a']!.status, AvailabilityStatus.available);
    expect(results['a']!.checked, isEmpty);
  });

  test(
    'unknown prerequisite statuses prevent a reciprocal acceptance lock',
    () {
      for (final owner in ['a', 'b']) {
        final results = _evaluate(
          [
            for (final (id, peer) in [('a', 'b'), ('b', 'a')])
              _seasonQuest(id, {
                'failConditions': [_conflict(peer)],
                if (id == owner)
                  'taskRequirements': [
                    {
                      'task': peer,
                      'status': ['new-source-status'],
                    },
                  ],
              }),
          ],
          states: {'b': TaskProgressState.started},
        );
        final result = results['a']!;
        expect(result.status, AvailabilityStatus.available);
        expect(result.checked, isEmpty);
        expect(
          result.unchecked,
          contains(const AlternativeStatusUnknown(taskId: 'b')),
        );
      }
    },
  );
}
