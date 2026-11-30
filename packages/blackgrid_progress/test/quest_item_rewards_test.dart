import 'dart:convert';

import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:test/test.dart';

import 'support/wire.dart';

void main() {
  test('parses ordered reward phases through shared objective rebuild', () {
    final catalog = _parse({
      'startRewards': {
        'items': [
          {'item': 'tool', 'count': 1, 'attributes': <String, Object?>{}},
          {'item': 'tool', 'count': 2},
        ],
      },
      'finishRewards': {
        'items': [
          {'item': 'cash', 'count': 300},
          {'item': 'tool', 'count': 3},
        ],
        'offerUnlock': [
          {'item': 'stock-only'},
        ],
      },
    });
    final task = catalog.tasksById['a']!;
    expect(task.objectives.single.isShared, isTrue);
    expect(task.toJson()['startItemRewards'], [
      {'itemId': 'tool', 'quantity': 1},
      {'itemId': 'tool', 'quantity': 2},
    ]);
    expect(task.toJson()['finishItemRewards'], [
      {'itemId': 'cash', 'quantity': 300},
      {'itemId': 'tool', 'quantity': 3},
    ]);
  });

  test('keeps malformed rewards local to their phase or quantity', () {
    for (final start in [
      null,
      'unknown',
      {'items': 'invalid'},
      {
        'items': [
          {'item': 'valid-but-in-unknown-phase', 'count': 1},
          {'item': '  ', 'count': 1},
        ],
      },
    ]) {
      final catalog = _parse({
        'startRewards': ?start,
        'finishRewards': {
          'items': [
            {'item': 'missing-count'},
            {'item': 'negative-count', 'count': -1},
            {'item': 'fractional-count', 'count': 1.5},
            {'item': 'wrong-type-count', 'count': '3'},
            {'item': 'valid-count', 'count': 4},
          ],
        },
      });
      final task = catalog.tasksById['a']!.toJson();
      expect(task['startItemRewards'], isNull, reason: '$start');
      expect(task['finishItemRewards'], [
        {'itemId': 'missing-count', 'quantity': null},
        {'itemId': 'negative-count', 'quantity': null},
        {'itemId': 'fractional-count', 'quantity': null},
        {'itemId': 'wrong-type-count', 'quantity': null},
        {'itemId': 'valid-count', 'quantity': 4},
      ], reason: '$start');
    }
  });

  test('distinguishes an empty reward phase from an absent phase', () {
    final task = _parse({
      'startRewards': {'items': <Object?>[]},
    }).tasksById['a']!.toJson();
    expect(task['startItemRewards'], isEmpty);
    expect(task['finishItemRewards'], isNull);
  });

  test(
    'restores known and unknown quantities through shared objective rebuild',
    () {
      const start = [
        {'itemId': 'tool', 'quantity': 1},
        {'itemId': 'tool', 'quantity': null},
      ];
      const finish = [
        {'itemId': 'cash', 'quantity': 43},
        {'itemId': 'tool', 'quantity': 2},
      ];
      final initial = ProgressCatalog.fromJson(
        _stored(
          firstTask: {'startItemRewards': start, 'finishItemRewards': finish},
        ),
      );
      final restored = ProgressCatalog.fromJson(
        jsonDecode(jsonEncode(initial)) as Map<String, Object?>,
      );
      final task = restored.tasksById['a']!;
      expect(task.objectives.single.isShared, isTrue);
      expect(task.toJson()['startItemRewards'], start);
      expect(task.toJson()['finishItemRewards'], finish);
    },
  );

  test('restores older tasks with rewards unknown and other facts intact', () {
    final restored = ProgressCatalog.fromJson(_stored());
    expect(restored.tasks.map((task) => task.id), ['a', 'b']);
    final task = restored.tasksById['a']!;
    expect(task.kappaRequired, isTrue);
    expect(task.lightkeeperRequired, isFalse);
    expect(task.prerequisites!.single.taskId, 'b');
    expect(task.prerequisites!.single.statuses, [TaskStatus.active]);
    expect(task.toJson()['startItemRewards'], isNull);
    expect(task.toJson()['finishItemRewards'], isNull);
  });

  test('rejects wrong-typed stored reward lists', () {
    expect(
      () => ProgressCatalog.fromJson(
        _stored(firstTask: {'finishItemRewards': 1}),
      ),
      throwsFormatException,
    );
  });
}

ProgressCatalog _parse(Map<String, Object?> rewards) {
  const shared = [
    {'id': 'shared', 'type': 'visit'},
  ];
  return parseWire(
    tasks: [
      taskWire('a', {'objectives': shared, ...rewards}),
      taskWire('b', {'objectives': shared}),
    ],
  );
}

Map<String, Object?> _stored({Map<String, Object?> firstTask = const {}}) => {
  'formatVersion': 1,
  'stations': <Object?>[],
  'tasks': [
    {
      ...CatalogTask(
        id: 'a',
        name: 'First quest',
        kappaRequired: true,
        lightkeeperRequired: false,
        prerequisites: [
          TaskPrerequisite(taskId: 'b', statuses: [TaskStatus.active]),
        ],
        objectives: [TaskObjective(id: 'shared')],
      ).toJson(),
      ...firstTask,
    },
    CatalogTask(
      id: 'b',
      name: 'Other quest',
      objectives: [TaskObjective(id: 'shared')],
    ).toJson(),
  ],
};
