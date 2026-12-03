import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:targrid/application/app_services.dart';
import 'package:targrid/application/map_controller.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/domain/settings.dart';
import 'package:targrid/maps/native_map_scene.dart';
import 'package:targrid/maps/prepared_map.dart';
import 'package:targrid/maps/prepared_map_loader.dart';
import 'package:targrid/maps/runtime_artwork_install.dart';
import 'package:targrid/maps/runtime_artwork_store.dart';

import '../maps/support/runtime_artwork_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an app restart resolves and renders the committed local map without any GET', () async {
    final fixture = await syntheticArtwork();
    final profile = await Directory.systemTemp.createTemp('targrid-app-art-');
    addTearDown(() => profile.delete(recursive: true));
    var gets = 0;
    AppServices open() => AppServices(
      artworkStore: RuntimeArtworkStore(profile),
      loadArtworkPlan: () async => fixture.plan,
      database: BlackgridDatabase(NativeDatabase.memory()),
      client: MockClient((req) async {
        final bytes = fixture.originals[req.url];
        if (bytes == null) return http.Response('', 404);
        gets++;
        return http.Response.bytes(bytes, 200);
      }),
    );
    final first = open();
    try {
      await first.initialize();
      expect(await first.settings.setMap('factory'), isTrue);
      final pin = CustomPin(
        id: 'keep',
        mapId: 'factory',
        x: .25,
        y: .5,
        frame: 'legacy-normalized',
        frameRevision: 0,
        label: 'Keep',
        updatedAt: DateTime.utc(2026),
      );
      expect(await first.settings.savePin(pin), isTrue);
      first.maps.updateViewport(const Size(380, 240));
      final local = _localScene(first);
      await first.artwork!.install();
      await local;
      expect(
        first.artwork!.availabilityFor('factory'),
        RuntimeArtworkAvailability.current,
      );
      expect(first.settings.pins.single.toJson(), pin.toJson());
      expect(first.maps.projectPin(first.settings.pins.single), isNotNull);
    } finally {
      await first.dispose();
    }
    final before = gets;
    expect(before, greaterThan(0));
    final second = open();
    try {
      await second.initialize();
      expect(await second.settings.setMap('factory'), isTrue);
      second.maps.updateViewport(const Size(380, 240));
      final local = _localScene(second);
      await second.artwork!.open();
      await local;
      expect(second.maps.pack!.byId['factory'], same(second.maps.scene!.map));
      expect(gets, before);
    } finally {
      await second.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'reports a refused scene and keeps the previous map until retry succeeds',
    () async {
      final fixture = await syntheticArtwork();
      final profile = await Directory.systemTemp.createTemp(
        'targrid-app-art-fallback-',
      );
      addTearDown(() => profile.delete(recursive: true));
      var refusesFactory = true;
      var refusals = 0;
      var gets = 0;
      late final AppServices services;
      final loader = PreparedMapPackLoader(
        loadLocalBytes: (path) async {
          if (refusesFactory &&
              path.startsWith('${localArtworkAssetPrefix}factory/')) {
            refusals++;
            throw const FormatException('Synthetic renderer input failure');
          }
          return services.artwork!.readAsset(path);
        },
      );
      final maps = MapController(
        loader: loader,
        resources: NativeMapResourceOwner(loader),
      );
      services = AppServices(
        mapController: maps,
        artworkStore: RuntimeArtworkStore(profile),
        loadArtworkPlan: () async => fixture.plan,
        database: BlackgridDatabase(NativeDatabase.memory()),
        client: MockClient((req) async {
          final bytes = fixture.originals[req.url];
          if (bytes == null) return http.Response('', 404);
          gets++;
          return http.Response.bytes(bytes, 200);
        }),
      );
      try {
        await services.initialize();
        expect(await services.settings.setMap('factory'), isTrue);
        maps.updateViewport(const Size(380, 240));
        await _sceneWhen(maps, (map) => map.id == 'factory');
        final previous = maps.scene;
        final artwork = services.artwork!;
        final observed = <RuntimeArtworkStage>[];
        void listener() {
          if (artwork.progressFor('factory') case final stage?) {
            observed.add(stage.stage);
          }
        }

        artwork.addListener(listener);
        await artwork.install();
        expect(refusals, 1);
        expect(
          artwork.progressFor('factory')?.stage,
          RuntimeArtworkStage.failed,
        );
        expect(observed, isNot(contains(RuntimeArtworkStage.ready)));
        expect(
          artwork.availabilityFor('factory'),
          RuntimeArtworkAvailability.bundled,
        );
        expect(maps.scene, same(previous));
        expect(artwork.canRetry, isTrue);
        final before = gets;
        refusesFactory = false;
        await artwork.install();
        expect(
          artwork.progressFor('factory')?.stage,
          RuntimeArtworkStage.ready,
        );
        expect(
          artwork.availabilityFor('factory'),
          RuntimeArtworkAvailability.current,
        );
        expect(maps.scene, isNot(same(previous)));
        expect(gets, before);
        artwork.removeListener(listener);
      } finally {
        await services.dispose();
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

Future<void> _localScene(AppServices services) => _sceneWhen(
  services.maps,
  (map) =>
      map.id == 'factory' &&
      map.components.any(
        (asset) => asset.path.startsWith(localArtworkAssetPrefix),
      ),
);

Future<void> _sceneWhen(
  MapController maps,
  bool Function(PreparedMap) predicate,
) {
  bool ready() => switch (maps.scene?.map) {
    final map? => predicate(map),
    null => false,
  };

  if (ready()) return Future.value();
  final done = Completer<void>();
  void listener() {
    if (!ready()) return;
    maps.removeListener(listener);
    done.complete();
  }

  maps.addListener(listener);
  return done.future;
}
