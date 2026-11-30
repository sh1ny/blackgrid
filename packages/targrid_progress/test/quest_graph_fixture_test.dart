import 'dart:io';

import 'package:test/test.dart';

import 'support/quest_graph_fixture.dart';

void main() {
  test('all supported projections match their source manifest', () {
    final fixtures = QuestGraphFixture.loadAll();
    expect(fixtures.map((fixture) => fixture.route), [
      'regular',
      'pve',
      'pvp-season',
    ]);
    for (final fixture in fixtures) {
      final route = fixture.route;
      final provenance = fixture.provenance;
      expect(provenance['sourceUrl'], 'https://json.tarkov.dev/$route/tasks');
      expect(provenance['fetchedAtUtc'], matches(r'^\d{4}-\d{2}-\d{2}T.+Z$'));
      expect(
        DateTime.parse(provenance['fetchedAtUtc'] as String).isUtc,
        isTrue,
      );
      expect(provenance['sourceSha256'], matches(r'^[a-f0-9]{64}$'));
      expect(
        fixture.tasks.length,
        provenance['sourceTaskCount'],
        reason: route,
      );
    }
  });

  test('rejects a changed projection against its recorded digest', () {
    final fixture = QuestGraphFixture.loadAll().first;
    final route = fixture.route;
    final valid = File('$questFixtureRoot/${route}_tasks.json')
        .readAsStringSync();
    final digest = fixture.provenance['projectionSha256'] as String;
    expect(
      () => verifyQuestProjection(route, '$valid ', digest),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains(route),
        ),
      ),
    );
  });
}
