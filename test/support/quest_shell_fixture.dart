import 'package:blackgrid/domain/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

import 'm1_harness.dart';
import 'pump_async.dart';

/// Publishes a quest catalog through the real shell's cache and mode path.
Future<void> installQuestCatalog(
  WidgetTester tester,
  M1Harness harness,
  CatalogSnapshot fixture,
) async {
  await tester.runAsync(() async {
    final services = harness.services;
    final existing = services.catalog.snapshot;
    harness.failNetwork = true;
    await harness.db.commitCatalog(
      CatalogSnapshot(
        mode: fixture.mode,
        revision: fixture.revision,
        observedAt: fixture.observedAt,
        items: {...?existing?.items, ...fixture.items},
        traders: existing?.traders ?? const {},
        requirements: existing?.requirements ?? const [],
        progressCatalog: fixture.progressCatalog,
      ),
    );
    if (services.catalog.mode == fixture.mode) {
      await services.catalog.setMode(fixture.mode);
    } else {
      expect(await services.setMode(fixture.mode), isTrue);
    }
  });
  await pumpUntilComplete(tester, () => harness.services.localProgress.settled);
  await tester.pumpAndSettle();
}
