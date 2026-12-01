import 'dart:convert';
import 'dart:io';

import 'package:targrid_progress/targrid_progress.dart';
import 'package:test/test.dart';

import 'support/wire.dart';

ProgressCatalog _parseTraders(Map<String, dynamic> traders) =>
    parseProgressCatalog(
      {
        'tasks': {'task-a': taskWire('task-a')},
      },
      {'station-a': stationWire('station-a')},
      {'trader-a', 'trader-b'},
      null,
      null,
      rawTraders: traders,
      traderDictionary: {'prapor-name': 'Prapor', 'fence-name': 'Fence'},
    );

Map<String, dynamic> _trader(
  String id,
  String name,
  String normalizedName,
  Object? levels,
) => {
  'id': id,
  'name': name,
  'normalizedName': normalizedName,
  'levels': levels,
};

void main() {
  test('keeps source trader levels in ascending order, including zero', () {
    final catalog = _parseTraders({
      'trader-a': _trader('trader-a', 'prapor-name', 'prapor', [
        {'level': 4},
        {'level': 1},
        {'level': 3},
        {'level': 2},
      ]),
      'trader-b': _trader('trader-b', 'fence-name', 'fence', [
        {'level': 2},
        {'level': 0},
        {'level': 1},
      ]),
    });

    final traders = {for (final trader in catalog.traders!) trader.id: trader};
    expect(traders.keys, unorderedEquals(['trader-a', 'trader-b']));
    expect(traders['trader-a']!.name, 'Prapor');
    expect(traders['trader-a']!.normalizedName, 'prapor');
    expect(traders['trader-a']!.levels, [1, 2, 3, 4]);
    expect(traders['trader-b']!.name, 'Fence');
    expect(traders['trader-b']!.normalizedName, 'fence');
    expect(traders['trader-b']!.levels, [0, 1, 2]);
    expect(catalog.tasks.single.id, 'task-a');
    expect(catalog.stations.single.id, 'station-a');
  });

  test('missing or invalid level numbers become unknown', () {
    final malformed = <String, Map<String, dynamic>>{
      'missing': <String, dynamic>{},
      'null': {'levels': null},
      'not a list': {'levels': '1'},
      'non-object row': {
        'levels': [1],
      },
      'missing number': {
        'levels': [<String, Object?>{}],
      },
      'malformed row beside valid level': {
        'levels': [
          {'level': 1},
          {'level': 2.5},
        ],
      },
      'negative': {
        'levels': [
          {'level': -1},
        ],
      },
      'fractional': {
        'levels': [
          {'level': 1.5},
        ],
      },
      'non-number': {
        'levels': [
          {'level': '2'},
        ],
      },
    };
    for (final entry in malformed.entries) {
      final badTrader = <String, dynamic>{
        'id': 'trader-a',
        'name': 'prapor-name',
        'normalizedName': 'prapor',
        ...entry.value,
      };
      final catalog = _parseTraders({
        'trader-a': badTrader,
        'trader-b': _trader('trader-b', 'fence-name', 'fence', [
          {'level': 2},
          {'level': 1},
        ]),
      });
      final traders = {
        for (final trader in catalog.traders!) trader.id: trader,
      };
      expect(traders['trader-a']!.levels, isNull, reason: entry.key);
      expect(traders['trader-b']!.levels, [1, 2], reason: entry.key);
      expect(catalog.tasks.single.id, 'task-a', reason: entry.key);
      expect(catalog.stations.single.id, 'station-a', reason: entry.key);
    }
  });

  test(
    'keeps frozen player level, standing and zero commerce for each rank',
    () {
      final fixture = jsonDecode(
        File('test/fixtures/tarkov_dev/trader_loyalty.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final catalog = _parseTraders(fixture['data'] as Map<String, dynamic>);
      final traders = {
        for (final trader in catalog.traders!) trader.normalizedName: trader,
      };
      final fence = traders['fence']!;
      expect(fence.levels, [0, 1, 2]);
      expect(fence.levelRequirements[0], (
        playerLevel: 1,
        standing: 0.0,
        commerce: 0,
      ));
      expect(fence.levelRequirements[2]?.standing, 6);
      final prapor = traders['prapor']!;
      expect(prapor.levelRequirements[2], (
        playerLevel: 6,
        standing: 0.7,
        commerce: 0,
      ));
      expect(prapor.levelRequirements[3]?.playerLevel, 21);
    },
  );

  test('keeps known facts beside malformed or missing requirements', () {
    final catalog = _parseTraders({
      'trader-a': _trader('trader-a', 'prapor-name', 'prapor', [
        {'level': 1, 'requiredPlayerLevel': '15', 'requiredReputation': 0},
        {'level': 2, 'requiredPlayerLevel': -1, 'requiredCommerce': 2000},
        {'level': 3, 'requiredCommerce': -1, 'requiredReputation': 0.25},
      ]),
    });
    final trader = catalog.traders!.single;
    expect(trader.levels, [1, 2, 3]);
    expect(trader.levelRequirements[1], (
      playerLevel: null,
      standing: 0.0,
      commerce: null,
    ));
    expect(trader.levelRequirements[2], (
      playerLevel: null,
      standing: null,
      commerce: 2000,
    ));
    expect(trader.levelRequirements[3]?.commerce, isNull);
    expect(trader.levelRequirements[3]?.standing, 0.25);
  });

  test('duplicate level numbers become unknown', () {
    final catalog = _parseTraders({
      'trader-a': _trader('trader-a', 'prapor-name', 'prapor', [
        {'level': 1},
        {'level': 2},
        {'level': 2},
      ]),
      'trader-b': _trader('trader-b', 'fence-name', 'fence', [
        {'level': 1},
        {'level': 2},
        {'level': 3},
      ]),
    });
    final traders = {for (final trader in catalog.traders!) trader.id: trader};
    expect(traders['trader-a']!.levels, isNull);
    expect(traders['trader-b']!.levels, [1, 2, 3]);
    expect(catalog.tasks.single.id, 'task-a');
    expect(catalog.stations.single.id, 'station-a');
  });
}
