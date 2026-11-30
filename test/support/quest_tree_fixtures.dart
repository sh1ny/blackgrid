import 'dart:convert';
import 'dart:io';

import 'package:blackgrid_progress/blackgrid_progress.dart';

import '../../packages/blackgrid_progress/test/support/quest_graph_fixture.dart'
    show questFixtureRoot, questFixtureRoutes, verifyQuestProjection;

/// Loads all three hash-verified quest projections from the app test root.
///
/// The frozen projections contain trader IDs but no trader dictionary, so the
/// fixture supplies the display names used to measure labels.
Map<String, ProgressCatalog> questTreeFixtures() {
  const root = 'packages/blackgrid_progress/$questFixtureRoot';
  final manifest = jsonDecode(
    File('$root/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final result = <String, ProgressCatalog>{};
  for (final route in questFixtureRoutes) {
    final projection = File('$root/${route}_tasks.json').readAsStringSync();
    final digest = manifest[route]['projectionSha256'] as String;
    verifyQuestProjection(route, projection, digest);
    final envelope = jsonDecode(projection) as Map<String, dynamic>;
    final parsed = parseProgressCatalog(
      envelope['data'],
      const <String, Object?>{},
      questFixtureTraders.keys.toSet(),
      null,
      null,
    );
    result[route] = ProgressCatalog(
      tasks: parsed.tasks,
      stations: const [],
      traders: [
        for (final MapEntry(:key, :value) in questFixtureTraders.entries)
          CatalogTraderLevels(id: key, name: value),
      ],
    );
  }
  return result;
}

/// Trader IDs and display names in the frozen projections.
const questFixtureTraders = {
  '54cb50c76803fa8b248b4571': 'Prapor',
  '54cb57776803fa99248b456e': 'Therapist',
  '579dc571d53a0658a154fbec': 'Fence',
  '58330581ace78e27b8b10cee': 'Skier',
  '5935c25fb3acc3127c3d8cd9': 'Peacekeeper',
  '5a7c2eca46aef81a7ca2145d': 'Mechanic',
  '5ac3b934156ae10c4430e83c': 'Ragman',
  '5c0647fdd443bc2504c2d371': 'Jaeger',
  '638f541a29ffd1183d187f57': 'Lightkeeper',
  '656f0f98d80a697f855d34b1': 'BTR Driver',
  '6617beeaa9cfa777ca915b7c': 'Ref',
};
