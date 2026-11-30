import 'dart:convert';
import 'dart:io';

import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:crypto/crypto.dart';

const questFixtureRoot = 'test/fixtures/quest_graph';
const questFixtureRoutes = ['regular', 'pve', 'pvp-season'];

final class QuestGraphFixture {
  QuestGraphFixture._(this.route, this.provenance, this.tasks);

  final String route;
  final Map<String, Object?> provenance;
  final Map<String, Map<String, dynamic>> tasks;

  ProgressCatalog parseCatalog() => parseProgressCatalog(
    {'tasks': tasks},
    <String, Object?>{},
    {for (final task in tasks.values) task['trader'] as String},
    null,
    null,
  );

  static List<QuestGraphFixture> loadAll() {
    final manifest = jsonDecode(
      File('$questFixtureRoot/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;
    return [for (final route in questFixtureRoutes) _load(route, manifest)];
  }

  static QuestGraphFixture _load(String route, Map<String, Object?> manifest) {
    final provenance = manifest[route] as Map<String, Object?>;
    final projection = File('$questFixtureRoot/${route}_tasks.json')
        .readAsStringSync();
    verifyQuestProjection(
      route,
      projection,
      provenance['projectionSha256'] as String,
    );
    final decoded = jsonDecode(projection) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>;
    final tasks = (data['tasks'] as Map<String, dynamic>)
        .cast<String, Map<String, dynamic>>();
    return QuestGraphFixture._(route, provenance, tasks);
  }
}

void verifyQuestProjection(String route, String projection, String digest) {
  final bytes = utf8.encode(projection.replaceAll('\r\n', '\n'));
  if (sha256.convert(bytes).toString() != digest) {
    throw FormatException('Quest fixture $route does not match its SHA-256');
  }
}
