import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart'
    as compiler;

import 'package:blackgrid/domain/map_coordinates.dart';
import 'package:blackgrid/domain/map_floors.dart';
import 'package:blackgrid/domain/map_geometry.dart';
import 'package:blackgrid/maps/native_map_scene.dart';
import 'package:blackgrid/maps/prepared_map.dart';
import 'package:blackgrid/maps/prepared_map_loader.dart';

import '../../tool/maps/calibration.dart';

import 'package:blackgrid/maps/live_map_normalizer.dart' show prepareMarkers;

import '../support/map_preparation_fixtures.dart'
    show preparedMapMetadataFixture;
import '../support/prepared_pack_manifest.dart';

Iterable<MapFloor> _overlays(PreparedMap map) {
  final policy = map.floorPolicy;
  return policy.floors.where((floor) => floor.id != policy.base.id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'pointer and manifest resolve exactly one immutable asset version',
    () async {
      final paths = <String>[];
      final loader = PreparedMapPackLoader(
        loadBytes: preparedPackBytes(
          preparedPackManifest(maps: [_vectorMap()]),
          requested: paths,
        ),
      );
      final pack = await loader.load();
      expect(pack.version, 'fixture');
      expect(
        pack.byId['interchange']!.components.first.path,
        'assets/maps/versions/fixture/overlay.vec',
      );
      expect(paths, [
        'assets/maps/active.json',
        'assets/maps/versions/fixture/manifest.json',
      ]);
      expect(identical(pack, await loader.load()), isTrue);
      final invalid = PreparedMapPackLoader(
        loadBytes: (_) async => _json({
          'schemaVersion': 1,
          'version': 'fixture',
          'manifest': 'versions/other/manifest.json',
        }),
      );
      await expectLater(invalid.load(), throwsFormatException);
    },
  );

  test('version-three inventory and artwork output closure load all thirteen maps without decoding', () async {
    final manifest = _completeManifest();
    final loaded = <String>[];
    final loader = _manifestLoader(manifest, loaded: loaded);
    final pack = await loader.load();
    expect(pack.maps.map((map) => map.id), _canonicalMapIds);
    expect(pack.byId.keys, _canonicalMapIds);
    expect(loaded, [
      'assets/maps/active.json',
      'assets/maps/versions/fixture/manifest.json',
    ]);
    expect(identical(await loader.load(), pack), isTrue);
    expect(() => pack.maps.clear(), throwsUnsupportedError);
    expect(() => pack.byId.clear(), throwsUnsupportedError);
  });

  test('version-three rejects missing duplicate or mismatched inventory and unclosed outputs', () async {
    final mutations = <void Function(Map<String, dynamic>)>[
      (manifest) => (manifest['maps'] as List).removeLast(),
      (manifest) => (manifest['supportedMapIds'] as List).removeLast(),
      (manifest) => (manifest['supportedMapIds'] as List)[12] = 'factory',
      (manifest) => (manifest['supportedMapIds'] as List)[12] = 'unprepared',
      (manifest) {
        (manifest['supportedMapIds'] as List)[12] = 'unprepared';
        (manifest['maps'] as List)[12]['id'] = 'unprepared';
      },
      (manifest) =>
          (manifest['maps'] as List)[12] = (manifest['maps'] as List).first,
      (manifest) => manifest.remove('outputs'),
      (manifest) => (manifest['outputs'] as List).removeWhere(
        (entry) => (entry['path'] as String).endsWith('.vec'),
      ),
      (manifest) => (manifest['outputs'] as List).removeWhere(
        (entry) => (entry['path'] as String).startsWith('artwork/labyrinth/'),
      ),
      (manifest) => (manifest['outputs'] as List).removeWhere(
        (entry) =>
            (entry['path'] as String).startsWith('artwork/dependencies/'),
      ),
      (manifest) => (manifest['outputs'] as List).add(
        (manifest['outputs'] as List).first,
      ),
      (manifest) =>
          (manifest['outputs'] as List).add({'path': '../escape.vec'}),
    ];
    for (var index = 0; index < mutations.length; index++) {
      final manifest = _completeManifest();
      mutations[index](manifest);
      await expectLater(
        _manifestLoader(manifest).load(),
        throwsFormatException,
        reason: 'closure mutation $index',
      );
    }
  });

  test('loader refuses preparation version 2 naming it', () async {
    final manifest = _completeManifest()..['preparationVersion'] = 2;
    await expectLater(
      _manifestLoader(manifest).load(),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          'Unsupported prepared map version 2.',
        ),
      ),
    );
  });

  test(
    'loader accepts supported format whatever toolchain is recorded',
    () async {
      final manifest = _completeManifest()
        ..['toolchain'] = {
          'xml': '9.9.9',
          'image': '9.9.9',
          'vector_graphics_compiler': '9.9.9',
          'vector_graphics': '9.9.9',
          'vector_graphics_codec': '9.9.9',
        };
      expect(manifest['vectorCodecFormat'], 1);
      final pack = await _manifestLoader(manifest).load();
      expect(pack.maps, hasLength(_canonicalMapIds.length));
    },
  );

  test('loader refuses format 2 naming both formats', () async {
    final manifest = _completeManifest()..['vectorCodecFormat'] = 2;
    await expectLater(
      _manifestLoader(manifest).load(),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          unsupportedVectorFormatMessage(2, preparedVectorCodecFormat),
        ),
      ),
    );
  });

  test('loader refuses a manifest without a vector format', () async {
    final absent = _completeManifest()..remove('vectorCodecFormat');
    final text = _completeManifest()..['vectorCodecFormat'] = '1';
    final fractional = _completeManifest()..['vectorCodecFormat'] = 1.5;
    for (final manifest in [absent, text, fractional]) {
      await expectLater(
        _manifestLoader(manifest).load(),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Pack vector format is not recorded.',
          ),
        ),
        reason: '${manifest['vectorCodecFormat']}',
      );
    }
  });

  test('loader reads only active.json and the generation it names', () async {
    final requested = <String>[];
    final loader = PreparedMapPackLoader(
      loadBytes: preparedPackBytes(_completeManifest(), requested: requested),
    );
    await loader.load();
    expect(requested, [
      'assets/maps/active.json',
      'assets/maps/versions/fixture/manifest.json',
    ]);
  });

  test(
    'broken active manifest is a load error and no other generation is read',
    () async {
      final requested = <String>[];
      final loader = PreparedMapPackLoader(
        loadBytes: (path) async {
          requested.add(path);
          if (path.endsWith('active.json')) {
            return preparedJsonBytes({
              'schemaVersion': 1,
              'version': 'broken',
              'manifest': 'versions/broken/manifest.json',
            });
          }
          return ByteData.sublistView(Uint8List.fromList(utf8.encode('{')));
        },
      );
      await expectLater(loader.load(), throwsFormatException);
      expect(requested, [
        'assets/maps/active.json',
        'assets/maps/versions/broken/manifest.json',
      ]);
    },
  );

  test('all-family parser preserves authored frames floors and runtime quest filter identities', () {
    // Structural/parity coverage only. Authored calibration is not an
    // independent numeric placement oracle for these map families.
    for (final entry in supportedMapSources.entries) {
      final raw = preparedMapMetadataFixture(entry.value);
      raw['markers'] = [
        _marker('item', 'questItems', details: {'questId': 'quest'}),
        _marker('objective', 'questObjectives', details: {'questId': 'quest'}),
        _marker('transit', 'transits'),
        _marker('scav', 'extracts', details: {'faction': 'Scav'}),
        _marker('pmc', 'extracts', details: {'faction': 'PMC'}),
        _marker('shared', 'extracts'),
        _marker('spawn', 'spawns', details: {'side': 'scav'}),
        _marker('hazard', 'hazards', details: {'outline': <Object>[]}),
      ];
      final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
      final authored = calibrationFor(entry.value);
      final frame = authored['artworkFrame'] as Map;
      expect(map.id, entry.key);
      expect(map.displayFrame.originalArtwork.width, frame['width']);
      expect(map.displayFrame.originalArtwork.height, frame['height']);
      expect(map.displayFrame.sceneExtent.width, frame['width']);
      expect(map.displayFrame.sceneExtent.height, frame['height']);
      expect(map.floorPolicy.floors.map((floor) => floor.id), [
        for (final floor in authored['floors'] as List) floor['id'],
      ]);
      expect(map.categories, {
        'QuestItems',
        'QuestObjectives',
        'Transits',
        'ScavExtracts',
        'PmcExtracts',
        'SharedExtracts',
        'ScavSpawns',
        'HazardZones',
      });
      expect(map.markers.take(2).map((marker) => marker.filterKey), [
        'QuestItems',
        'QuestObjectives',
      ]);
      expect(map.markers.first.details['questId'], 'quest');
      expect(() => map.categories.clear(), throwsUnsupportedError);
      expect(() => map.markers.first.details.clear(), throwsUnsupportedError);
      expect(() => map.components.clear(), throwsUnsupportedError);
      expect(() => map.tiles.clear(), throwsUnsupportedError);
    }
    final explicit = PreparedMarker.fromJson({
      ..._marker('authored-key', 'questItems'),
      'filterKey': 'QuestItems',
    });
    expect(explicit.filterKey, 'QuestItems');
  });

  test('production-shaped spawns and bosses classify by sides and mob', () {
    String key(String category, Map<String, dynamic> details) =>
        PreparedMarker.fromJson(_marker('m', category, details: details))
            .filterKey;
    expect(
      key('spawns', {
        'sides': ['scav'],
        'categories': ['bot'],
      }),
      'ScavSpawns',
    );
    expect(
      key('spawns', {
        'sides': ['pmc'],
        'categories': ['player'],
      }),
      'PmcSpawns',
    );
    expect(
      key('spawns', {
        'sides': ['all'],
        'categories': ['player'],
      }),
      'PmcSpawns',
    );
    expect(
      key('spawns', {
        'sides': ['none'],
      }),
      'PmcSpawns',
    );
    expect(key('spawns', {'sides': <Object>[]}), 'PmcSpawns');
    expect(key('spawns', {'side': 'scav'}), 'ScavSpawns');
    expect(key('spawns', const {}), 'PmcSpawns');
    expect(
      PreparedMarker.fromJson({
        ..._marker(
          'authored',
          'spawns',
          details: {
            'sides': ['scav'],
          },
        ),
        'filterKey': 'PmcSpawns',
      }).filterKey,
      'PmcSpawns',
    );
    expect(
      key('bosses', {'mob': 'sectantPriest', 'spawnChance': 0.1}),
      'CultistSpawns',
    );
    expect(key('bosses', {'mob': 'sectantWarrior'}), 'CultistSpawns');
    expect(
      key('bosses', {'mob': 'bossTagilla', 'spawnChance': 0.35}),
      'BossSpawns',
    );
  });

  for (final source in [
    'shoreline',
    'streets-of-tarkov',
    'ground-zero',
    'terminal',
  ]) {
    test(
      '$source native ordering paints attached First_Floor with base and manual overlays',
      () async {
        final raw = preparedMapMetadataFixture(source);
        // Synthetic pixels, deliberately independent of actual artwork placement.
        // First is last in source DOM order even though owned by the base floor.
        final order = (raw['layerOrder'] as List).cast<String>();
        order.remove('First_Floor');
        order.add('First_Floor');
        final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
        final loaded = <String>[];
        final owner = NativeMapResourceOwner(
          PreparedMapPackLoader(
            loadBytes: (path) async {
              loaded.add(path);
              if (path.contains('/dependencies/')) {
                throw StateError(
                  'Alternate rendition must not decode or paint',
                );
              }
              final id = path.split('/').last.replaceAll('.vec', '');
              final fill = id == 'First_Floor' ? '#0000ff' : '#ff0000';
              final x = id == 'First_Floor' ? 4 : 0;
              return _vector(
                '<rect x="$x" y="0" width="16" height="16" fill="$fill"/>',
              );
            },
          ),
        );
        addTearDown(owner.dispose);
        var selected = map.floorPolicy.reset();
        Future<void> assertScene() async {
          final scene = (await owner.loadScene(
            map,
            selected,
            MapViewTransform(),
            const ui.Size(32, 32),
            isCurrent: () => true,
          ))!;
          try {
            final pixels = await _render(scene, 32);
            expect(_rgba(pixels, 32, 2, 2), [255, 0, 0, 255]);
            // Attached First_Floor paints last within the base. A selected
            // overlay fades the base with its attached layers and paints over
            // them (#130).
            final overlaid = selected.selectedOverlayIds.isNotEmpty;
            expect(
              _rgba(pixels, 32, 8, 8),
              overlaid ? [255, 0, 0, 255] : [0, 0, 255, 255],
            );
            // Only First_Floor covers x 16..20: 20% blue, premultiplied.
            expect(
              _rgba(pixels, 32, 18, 8),
              overlaid ? [0, 0, 51, 51] : [0, 0, 255, 255],
            );
            expect(_rgba(pixels, 32, 24, 24), [0, 0, 0, 0]);
          } finally {
            scene.dispose();
          }
        }

        await assertScene();
        expect(loaded, [
          for (final component in map.components)
            if (component.floorId == map.floorPolicy.base.id) component.path,
        ]);
        for (final overlay in _overlays(map)) {
          selected = selected.toggle(overlay.id);
          await assertScene();
        }
        expect(
          loaded.toSet(),
          map.components.map((component) => component.path).toSet(),
        );
        expect(owner.imageDecodedBytes, 0);
        expect(owner.reservedImageBytes, 0);
        selected = selected.selectOnly(map.floorPolicy.base.id);
        await assertScene();
      },
    );
  }

  test('Ground Zero alternate grids are complete original-frame immutable dependencies', () {
    final raw = preparedMapMetadataFixture('ground-zero');
    final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
    expect(map.kind, 'vector');
    expect(map.tiles, isEmpty);
    expect(map.tileLayout, isNull);
    expect(map.rasterDependencies.map((dependency) => dependency.id), [
      'Ground_Level',
      'Second_Floor',
      'Third_Floor',
      'Underground_Level',
    ]);
    for (final dependency in map.rasterDependencies) {
      expect(dependency.frame.width, 4096);
      expect(dependency.frame.height, 4096);
      expect(
        dependency.sourceUrl,
        startsWith('https://assets.tarkov.dev/maps/groundzero/'),
      );
      expect(dependency.assetPaths.length, 256);
      expect(dependency.assetPaths.toSet().length, 256);
      expect(
        dependency.assetPaths.first,
        'fixture/artwork/dependencies/groundzero/${dependency.id}/0/0.png',
      );
      expect(
        dependency.assetPaths.last,
        'fixture/artwork/dependencies/groundzero/${dependency.id}/15/15.png',
      );
      expect(() => dependency.assetPaths.clear(), throwsUnsupportedError);
    }
    expect(() => map.rasterDependencies.clear(), throwsUnsupportedError);
    (raw['rasterDependencies'] as List).clear();
    expect(map.rasterDependencies.length, 4);
  });

  test('Ground Zero rejects malformed dependency grids frames paths and floor ownership', () {
    final mutations = <void Function(Map<String, dynamic>)>[
      (dependency) => (dependency['artwork']['tiles'] as List).removeLast(),
      (dependency) => (dependency['artwork']['tiles'] as List)[255] =
          (dependency['artwork']['tiles'] as List).first,
      (dependency) => dependency['artwork']['tiles'][0]['x'] = 16,
      (dependency) => dependency['artwork']['tiles'][0]['y'] = -1,
      (dependency) => dependency['artwork']['tiles'][0]['x'] = 0.5,
      (dependency) => dependency['artwork']['tiles'][0].remove('empty'),
      (dependency) =>
          dependency['artwork']['tiles'][0]['path'] = '../escape.png',
      (dependency) => dependency['displayFrame']['width'] = 2800,
      (dependency) => dependency['displayFrame']['height'] = 2048,
      (dependency) => dependency['displayFrame']['tileStride'] = 175,
      (dependency) => dependency['displayFrame']['tileImageExtent'] = 256.5,
      (dependency) => dependency['displayFrame']['nativeTilePixels'] = 512,
      (dependency) => dependency['id'] = 'First_Floor',
      (dependency) => dependency['sourceTileUrl'] = '',
      (dependency) {
        for (final tile in dependency['artwork']['tiles'] as List) {
          tile['empty'] = true;
        }
      },
    ];
    for (var index = 0; index < mutations.length; index++) {
      final raw = preparedMapMetadataFixture('ground-zero');
      mutations[index]((raw['rasterDependencies'] as List).first);
      expect(
        () => PreparedMap.fromJson(raw, assetRoot: 'fixture/'),
        throwsFormatException,
        reason: 'dependency mutation $index',
      );
    }
    final duplicate = preparedMapMetadataFixture('ground-zero');
    (duplicate['rasterDependencies'] as List).add(
      (duplicate['rasterDependencies'] as List).first,
    );
    expect(
      () => PreparedMap.fromJson(duplicate, assetRoot: 'fixture/'),
      throwsFormatException,
    );
  });

  for (final entry in <String, Set<String>>{
    'customs': {'Fourth_Floor'},
    'reserve': {'Second_Floor', 'Third_Floor', 'Fourth_Floor', 'Fifth_Floor'},
  }.entries) {
    test(
      '${entry.key} abstract SVG keeps raster tiles to its tile-only floors',
      () async {
        // Synthetic artwork exercises loading only; overlay placement is
        // covered against tarkov.dev's CRS in its own test.
        final map = PreparedMap.fromJson(
          preparedMapMetadataFixture(entry.key),
          assetRoot: 'fixture/',
        );
        expect(map.kind, 'vector');
        expect(map.tiles.map((tile) => tile.floorId).toSet(), entry.value);
        final scenes = _FloorFadeScenes(map);
        addTearDown(scenes.dispose);
        await scenes.baseAlpha(map.floorPolicy.reset());
        expect(scenes.loadedTiles, isEmpty);
        for (final floor in _overlays(map)) {
          scenes.loaded.clear();
          await scenes.baseAlpha(map.floorPolicy.reset().selectOnly(floor.id));
          if (entry.value.contains(floor.id)) {
            expect(
              map.tiles.where((tile) => tile.floorId == floor.id),
              isNotEmpty,
            );
          } else {
            expect(scenes.loadedTiles, isEmpty, reason: floor.id);
          }
        }
      },
    );
  }

  // #130: a chosen floor fades the base whatever it is drawn with. Base
  // artwork is opaque; overlay artwork stays clear of the probe pixel, so the
  // probe shows only how strongly the base is drawn.
  Future<Map<String, int>> fadedBaseAlphas(String key) async {
    final map = PreparedMap.fromJson(
      preparedMapMetadataFixture(key),
      assetRoot: 'fixture/',
    );
    expect(map.floorPolicy.exclusive, isFalse);
    expect(_overlays(map), isNotEmpty);
    final scenes = _FloorFadeScenes(map);
    try {
      expect(await scenes.baseAlpha(map.floorPolicy.reset()), 255);
      return {
        for (final floor in _overlays(map))
          floor.id: await scenes.baseAlpha(
            map.floorPolicy.reset().selectOnly(floor.id),
          ),
      };
    } finally {
      scenes.dispose();
    }
  }

  for (final key in ['reserve', 'streets-of-tarkov', 'the-lab']) {
    test('$key: every non-base floor fades the base', () async {
      final alphas = await fadedBaseAlphas(key);
      for (final MapEntry(key: floor, value: alpha) in alphas.entries) {
        expect(alpha, inExclusiveRange(0, 128), reason: floor);
      }
      expect(
        alphas.values.toSet(),
        hasLength(1),
        reason: 'one fade strength for every floor: $alphas',
      );
    });
  }

  test(
    'vector, tile and raster floors fade the base at one strength',
    () async {
      final reserve = await fadedBaseAlphas('reserve');
      final labs = await fadedBaseAlphas('the-lab');
      // Bunkers is vector artwork, Second_Floor tiles over vector artwork, and
      // Labs a raster map.
      expect(reserve['Bunkers'], inExclusiveRange(0, 128));
      expect(reserve['Second_Floor'], reserve['Bunkers']);
      expect(labs['Second_Level'], reserve['Bunkers']);
    },
  );

  // #130: the pack's layer order can put the base after a chosen floor (on
  // Factory, Basement comes before Ground_Floor; on Streets, First_Floor comes
  // after Underground_Level). The faded base must still stay under it.
  for (final key in ['reserve', 'streets-of-tarkov']) {
    test(
      '$key: a chosen floor stays over a base later in layer order',
      () async {
        final raw = preparedMapMetadataFixture(key);
        final baseComponents =
            (raw['floors'] as List).singleWhere(
                  (floor) => floor['base'] == true,
                )['artwork']['components']
                as List;
        final baseIds = {
          for (final component in baseComponents) component['id'],
        };
        final order = (raw['layerOrder'] as List).cast<String>();
        raw['layerOrder'] = [
          ...order.where((id) => !baseIds.contains(id)),
          ...order.where(baseIds.contains),
        ];
        final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
        final base = map.floorPolicy.base.id;
        expect(map.components.last.floorId, base);
        final scenes = _FloorFadeScenes(map);
        addTearDown(scenes.dispose);
        final vectorFloors = [
          for (final floor in _overlays(map))
            if (map.components.any((c) => c.floorId == floor.id)) floor.id,
        ];
        expect(vectorFloors, isNotEmpty);
        for (final floor in vectorFloors) {
          final pixels = await scenes.render(
            map.floorPolicy.reset().selectOnly(floor),
          );
          for (final x in [
            _FloorFadeScenes.attachedX,
            _FloorFadeScenes.baseX,
          ]) {
            expect(_rgba(pixels, 32, x, 0), [
              0,
              255,
              0,
              255,
            ], reason: '$floor x=$x');
          }
          expect(
            _rgba(pixels, 32, _FloorFadeScenes.baseX, 16)[3],
            inExclusiveRange(0, 128),
            reason: floor,
          );
        }
      },
    );
  }

  // #130: raster overlay tiles stay over the faded base, at full strength,
  // even when the base is last in the prepared floor array.
  for (final baseLast in [false, true]) {
    test('the-lab: raster overlay tiles stay over the faded base'
        '${baseLast ? ' listed last' : ''}', () async {
      final raw = preparedMapMetadataFixture('the-lab');
      if (baseLast) {
        final floors = (raw['floors'] as List)
          ..sort(
            (a, b) => (a['base'] == true ? 1 : 0) - (b['base'] == true ? 1 : 0),
          );
        expect(floors.last['base'], isTrue);
      }
      final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
      expect(map.components, isEmpty, reason: 'only tiles draw on Labs');
      final scenes = _FloorFadeScenes(map);
      addTearDown(scenes.dispose);
      for (final floor in _overlays(map)) {
        final pixels = await scenes.render(
          map.floorPolicy.reset().selectOnly(floor.id),
        );
        expect(_rgba(pixels, 32, 0, 0), [0, 0, 255, 255], reason: floor.id);
        expect(_rgba(pixels, 32, _FloorFadeScenes.baseX, 16), [
          51,
          0,
          0,
          51,
        ], reason: floor.id);
      }
    });
  }

  test('base and its attached layers alone stay at full strength', () async {
    final map = PreparedMap.fromJson(
      preparedMapMetadataFixture('streets-of-tarkov'),
      assetRoot: 'fixture/',
    );
    expect(map.floorPolicy.base.attachedLayerIds, ['First_Floor']);
    final scenes = _FloorFadeScenes(map);
    addTearDown(scenes.dispose);
    final base = await scenes.render(map.floorPolicy.reset());
    expect(_rgba(base, 32, _FloorFadeScenes.baseX, 16)[3], 255);
    expect(_rgba(base, 32, _FloorFadeScenes.attachedX, 16)[3], 255);
    final faded = await scenes.render(
      map.floorPolicy.reset().selectOnly('Second_Floor'),
    );
    expect(
      _rgba(faded, 32, _FloorFadeScenes.attachedX, 16)[3],
      inExclusiveRange(0, 128),
      reason: 'an attached layer fades with its base',
    );
  });

  test(
    'icebreaker: a chosen floor hides the base instead of fading it',
    () async {
      final map = PreparedMap.fromJson(
        preparedMapMetadataFixture('icebreaker'),
        assetRoot: 'fixture/',
      );
      expect(map.floorPolicy.exclusive, isTrue);
      final scenes = _FloorFadeScenes(map);
      addTearDown(scenes.dispose);
      expect(await scenes.baseAlpha(map.floorPolicy.reset()), 255);
      final other = _overlays(map).first;
      expect(
        await scenes.baseAlpha(map.floorPolicy.reset().selectOnly(other.id)),
        0,
      );
    },
  );

  test('Labyrinth native raster has one scene and no inferred automatic height bands', () async {
    final raw = preparedMapMetadataFixture('the-labyrinth');
    final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
    expect(map.components, isEmpty);
    expect(map.rasterDependencies, isEmpty);
    expect(map.floorPolicy.floors.map((floor) => floor.id), ['Main_Level']);
    expect(map.floorPolicy.base.extents, isEmpty);
    expect(map.floorPolicy.supportsAutomaticHeight, isFalse);
    expect(map.displayFrame.originalArtwork.width, 4096);
    expect(map.displayFrame.originalArtwork.height, 4096);
    expect(map.tileLayout!.displayStride.width, 256);
    expect(map.tileLayout!.nativeTilePixels.width, 256);
    expect((raw['geometry'] as Map)['rotation'], 270);
    expect((raw['geometry'] as Map)['affine'], [2.115, 85.5, 2.115, 128]);
    expect(
      map.floorPolicy.floorForPosition(GamePoint(0, 0, height: 1)),
      isNull,
    );
    final loaded = <String>[];
    final owner = NativeMapResourceOwner(
      PreparedMapPackLoader(
        loadBytes: (path) async {
          loaded.add(path);
          return _png();
        },
      ),
    );
    addTearDown(owner.dispose);
    final scene = (await owner.loadScene(
      map,
      map.floorPolicy.reset(),
      MapViewTransform(),
      const ui.Size(32, 32),
      isCurrent: () => true,
    ))!;
    addTearDown(scene.dispose);
    expect(loaded, ['fixture/artwork/labyrinth/Main_Level/0/0.png']);
    final pixels = await _render(scene, 32);
    expect(_rgba(pixels, 32, 0, 0), [255, 0, 0, 255]);
    expect(_rgba(pixels, 32, 8, 8), [0, 0, 0, 0]);
    expect(owner.imageDecodedBytes, 256 * 256 * 4);
    expect(owner.pictureApproximateBytes, 0);
  });

  test('native components retain global ordering and exact zero-blur offset shadow', () async {
    final map = PreparedMap.fromJson(_vectorMap(), assetRoot: 'fixture/');
    final assets = {
      'fixture/base.vec': _vector(
        '<rect x="4" y="4" width="4" height="4" fill="#ff0000"/>',
      ),
      'fixture/overlay.vec': _vector(
        '<rect x="16" y="4" width="2" height="4" fill="#0000ff"/>',
      ),
    };
    final owner = NativeMapResourceOwner(
      PreparedMapPackLoader(loadBytes: (path) async => assets[path]!),
    );
    addTearDown(owner.dispose);
    final scene = (await owner.loadScene(
      map,
      map.floorPolicy.reset().selectOnly('Second'),
      MapViewTransform(),
      const ui.Size(32, 32),
      isCurrent: () => true,
    ))!;
    addTearDown(scene.dispose);
    final pixels = await _render(scene, 32);
    // The selected overlay fades the base to 20% (#130); premultiplied RGBA.
    expect(_rgba(pixels, 32, 6, 6), [51, 0, 0, 51]);
    // The faded base and its exact dx=12, sigma=0 alpha shadow paint under
    // the selected overlay (#130), although the base is the first floor.
    expect(_rgba(pixels, 32, 17, 6), [0, 0, 255, 255]);
    // Where the overlay does not reach, the shadow shows, faded with the base.
    expect(_rgba(pixels, 32, 19, 6), [0, 0, 0, 51]);
    expect(_rgba(pixels, 32, 10, 6), [0, 0, 0, 0]);
    expect(owner.pictureApproximateBytes, greaterThan(0));
    expect(owner.imageDecodedBytes, 0);
    expect(owner.accountedBytes, lessThanOrEqualTo(owner.maxBytes));
  });

  test(
    'prepared array keeps a middle base without changing initial visibility',
    () {
      final raw = _rasterMap();
      final floors = (raw['floors'] as List).cast<Map<String, dynamic>>();
      final lower = <String, dynamic>{
        ...floors.last,
        'id': 'Lower',
        'artwork': {'tiles': <Object>[]},
      };
      raw['floors'] = [lower, ...floors];
      final policy = PreparedMap.fromJson(
        raw,
        assetRoot: 'fixture/',
      ).floorPolicy;
      expect(policy.floors.map((floor) => floor.id), [
        'Lower',
        'Base',
        'Upper',
      ]);
      expect(policy.base.id, 'Base');
      expect(policy.reset().visibleLayerIds, ['Base']);
    },
  );

  test('reordered Labs tiles keep the incumbent paint stack', () async {
    final raw = _rasterMap();
    final floors = (raw['floors'] as List).cast<Map<String, dynamic>>();
    for (final floor in floors) {
      floor['exclusive'] = false;
    }
    final technical = <String, dynamic>{
      ...floors.last,
      'id': 'Technical',
      'artwork': {
        'tiles': [
          {'x': 0, 'y': 0, 'empty': false, 'path': 'technical-0.png'},
        ],
      },
    };
    final owner = NativeMapResourceOwner(
      PreparedMapPackLoader(
        loadBytes: (path) async =>
            _png(red: path.contains('technical') ? 200 : 100),
      ),
    );
    addTearDown(owner.dispose);
    for (final order in [
      [...floors, technical],
      [technical, ...floors],
    ]) {
      raw['floors'] = order;
      final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
      final scene = (await owner.loadScene(
        map,
        map.floorPolicy.reset().toggle('Upper').toggle('Technical'),
        MapViewTransform(),
        const ui.Size(32, 32),
        isCurrent: () => true,
      ))!;
      try {
        expect(_rgba(await _render(scene, 32), 32, 0, 0), [200, 0, 0, 255]);
      } finally {
        scene.dispose();
      }
    }
  });

  test('raster demand decodes only visible active floors and evicts unleased tiles', () async {
    final map = PreparedMap.fromJson(_rasterMap(), assetRoot: 'fixture/');
    final bytes = _png();
    final loaded = <String>[];
    final owner = NativeMapResourceOwner(
      PreparedMapPackLoader(
        loadBytes: (path) async {
          loaded.add(path);
          return bytes;
        },
      ),
      maxBytes: 256 * 256 * 4,
    );
    addTearDown(owner.dispose);
    final base = map.floorPolicy.reset();
    final first = (await owner.loadScene(
      map,
      base,
      MapViewTransform(),
      const ui.Size(200, 200),
      isCurrent: () => true,
    ))!;
    expect(loaded, ['fixture/base-0.png']);
    expect(owner.imageDecodedBytes, 256 * 256 * 4);
    expect(
      first.matchesDemand(
        base,
        MapViewTransform(translationX: 10),
        const ui.Size(180, 180),
      ),
      isTrue,
    );
    first.dispose();
    final second = (await owner.loadScene(
      map,
      base,
      MapViewTransform(translationX: -256),
      const ui.Size(200, 200),
      isCurrent: () => true,
    ))!;
    expect(loaded, ['fixture/base-0.png', 'fixture/base-1.png']);
    expect(owner.retainedResourceCount, 1);
    expect(owner.accountedBytes, 256 * 256 * 4);
    second.dispose();
    final upper = (await owner.loadScene(
      map,
      base.selectOnly('Upper'),
      MapViewTransform(),
      const ui.Size(200, 200),
      isCurrent: () => true,
    ))!;
    expect(loaded.last, 'fixture/upper-0.png');
    expect(owner.retainedResourceCount, 1);
    upper.dispose();
    owner.dispose();
    expect(owner.accountedBytes, 0);
    expect(owner.retainedResourceCount, 0);
    expect(owner.reservedImageBytes, 0);
  });

  test(
    'superseded bytes and disposed owners cannot publish late resources',
    () async {
      final map = PreparedMap.fromJson(_rasterMap(), assetRoot: 'fixture/');
      final gate = Completer<ByteData>();
      final owner = NativeMapResourceOwner(
        PreparedMapPackLoader(loadBytes: (_) => gate.future),
      );
      var current = true;
      final demand = owner.loadScene(
        map,
        map.floorPolicy.reset(),
        MapViewTransform(),
        const ui.Size(200, 200),
        isCurrent: () => current,
      );
      current = false;
      gate.complete(_png());
      expect(await demand, isNull);
      expect(owner.retainedResourceCount, 0);
      expect(owner.accountedBytes, 0);
      owner.dispose();
      expect(
        await owner.loadScene(
          map,
          map.floorPolicy.reset(),
          MapViewTransform(),
          const ui.Size(200, 200),
          isCurrent: () => true,
        ),
        isNull,
      );
    },
  );

  test(
    'invalid raster dimensions fail instead of scaling or filling silently',
    () async {
      final map = PreparedMap.fromJson(_rasterMap(), assetRoot: 'fixture/');
      final owner = NativeMapResourceOwner(
        PreparedMapPackLoader(loadBytes: (_) async => _png(width: 128)),
      );
      addTearDown(owner.dispose);
      await expectLater(
        owner.loadScene(
          map,
          map.floorPolicy.reset(),
          MapViewTransform(),
          const ui.Size(200, 200),
          isCurrent: () => true,
        ),
        throwsFormatException,
      );
      expect(owner.accountedBytes, 0);
      expect(owner.reservedImageBytes, 0);
    },
  );

  test('Labs source landmarks and native revision-one pins share the displayed tile frame', () {
    final map = PreparedMap.fromJson(
      _calibratedRasterMap('the-lab'),
      assetRoot: 'fixture/',
    );
    // Independently labelled features in the original 4096-pixel tile frame.
    // The full displayed frame is 2800 pixels; seam extent is not its stride.
    for (final (name, x, z, nativeX, nativeY, tolerance) in [
      ('Parking Gate', -231.46, -457.77, 420.0, 1420.0, 90.0),
      ('Hangar Gate', -170.49, -218.87, 3640.0, 2240.0, 90.0),
      ('Main Elevator', -282.69, -334.73, 2075.0, 730.0, 45.0),
      ('Medical Block Elevator', -112.3, -344.04, 1950.0, 3025.0, 45.0),
      ('Cargo Elevator', -111.79, -408.55, 1080.0, 3030.0, 55.0),
    ]) {
      final scene = map.gameToScene(GamePoint(x, z));
      final expectedX = nativeX * 175 / 256;
      final expectedY = nativeY * 175 / 256;
      expect(scene.x, closeTo(expectedX, tolerance * 175 / 256), reason: name);
      expect(scene.y, closeTo(expectedY, tolerance * 175 / 256), reason: name);
      final pin = MapPinCoordinates(
        mapId: 'thelab',
        point: ArtworkPoint(nativeX / 4096, nativeY / 4096),
        frame: MapCoordinateFrame.labsNativeNormalized,
      );
      final pinScene = map.displayFrame.artworkToScene(
        map.pinProjector.pinToArtwork(pin),
      );
      expect(pinScene.x, closeTo(expectedX, 1e-9), reason: name);
      expect(pinScene.y, closeTo(expectedY, 1e-9), reason: name);
      final restored = map.geometry.artworkToGame(
        map.displayFrame.sceneToArtwork(scene),
      );
      expect(restored.x, closeTo(x, 1e-9), reason: name);
      expect(restored.z, closeTo(z, 1e-9), reason: name);
    }
    final offMap = map.gameToScene(GamePoint(-500, -600));
    expect(offMap.x, lessThan(0));
    expect(offMap.y, lessThan(0));
    final restored = map.geometry.artworkToGame(
      map.displayFrame.sceneToArtwork(offMap),
    );
    expect(restored.x, closeTo(-500, 1e-9));
    expect(restored.z, closeTo(-600, 1e-9));
  });

  test('evidenced Icebreaker marker ownership wins without changing source heights or bands', () {
    // Minimal source records preserve the real public marker identities and
    // coordinates. The unrelated same-name record must not inherit a floor.
    final snapshot = <String, dynamic>{
      'data': {
        'maps': {
          'icebreaker': {
            'id': 'icebreaker',
            'normalizedName': 'icebreaker',
            'extracts': [
              {
                'id': '9bf65c4c24d0153f1542a90ddabadb37198ab9ff',
                'name': 'Heli',
                'position': {'x': .28, 'y': 22.56, 'z': -66.03},
                'bottom': 21.06,
                'top': 24.06,
                'outline': [
                  {'x': 5.01, 'y': 21.06, 'z': -73.71},
                  {'x': -4.99, 'y': 21.06, 'z': -73.34},
                  {'x': -4.45, 'y': 21.06, 'z': -58.35},
                  {'x': 5.55, 'y': 21.06, 'z': -58.72},
                ],
              },
              {
                'id': 'unrelated',
                'name': 'Heli',
                'position': {'x': 0, 'y': 22.56, 'z': 0},
              },
            ],
            'locks': [
              {
                'id': 'f680d37a9e9c4f7b4673a2cd1bedd4a8ed73e104',
                'key': '69bb3f278af9f360ee010a7a',
                'position': {'x': -5.25, 'y': 35.64, 'z': 28.39},
              },
            ],
            'bosses': <Object>[],
          },
        },
      },
    };
    final raw = _calibratedRasterMap('icebreaker');
    raw['markers'] = [
      for (final marker in prepareMarkers(snapshot, {
        'Heli': 'Helicopter',
      }, raw))
        Map<String, dynamic>.from(marker),
    ];
    final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
    final helicopter = map.markers.first;
    expect(helicopter.floorId, 'Helipad');
    expect(helicopter.position.height, 22.56);
    expect(helicopter.heightBand!.min, 21.06);
    expect(helicopter.heightBand!.max, 24.06);
    expect(
      helicopter.outline.map((point) => point.height),
      everyElement(21.06),
    );
    expect(helicopter.details['position'], {'x': .28, 'y': 22.56, 'z': -66.03});
    expect(
      helicopter.source['floorAssignment'],
      containsPair('basis', 'helicopter-extraction-at-physical-helipad-centre'),
    );
    bool visibleOn(String floorId) => map.floorPolicy
        .reset()
        .selectOnly(floorId)
        .isVisible(
          floorId: helicopter.floorId,
          unknownHeight: UnknownHeightVisibility.hidden,
        );
    expect(visibleOn('Helipad'), isTrue);
    expect(visibleOn('Gym_Canteen'), isFalse);
    expect(map.markers[1].floorId, isNull);
    final serverDoor = map.markers[2];
    expect(serverDoor.floorId, 'Officers_Deck');
    expect(serverDoor.position.height, 35.64);
    expect(
      map.floorPolicy
          .reset()
          .selectOnly('Officers_Deck')
          .isVisible(
            floorId: serverDoor.floorId,
            unknownHeight: UnknownHeightVisibility.hidden,
          ),
      isTrue,
    );
  });

  test(
    'Labs native full frame and crop remain separate from display stride',
    () {
      final raw = _rasterMap();
      raw['id'] = 'thelab';
      raw['geometry'] = {
        'rotation': 0,
        'affine': [1, 0, 1, 256],
        'bounds': [
          [0, 0],
          [256, 256],
        ],
        'nativeZoom': 4,
        'coordinateRevision': 1,
        'pinFrame': 'labs-native-normalized',
        'projection': 'native-pixels',
      };
      raw['artworkFrame'] = {
        'width': 2800,
        'height': 2800,
        'tileStride': 175,
        'tileImageExtent': 175.5,
        'nativeTilePixels': 256,
      };
      raw['displayCrop'] = {
        'left': 100,
        'top': 50,
        'right': 2800,
        'bottom': 2800,
      };
      final map = PreparedMap.fromJson(raw, assetRoot: 'fixture/');
      final point = map.geometry.artworkToGame(
        map.displayFrame.sceneToArtwork(
          map.displayFrame.artworkToScene(
            map.geometry.gameToArtwork(GamePoint(128, 128)),
          ),
        ),
      );
      expect(point.x, closeTo(128, 1e-9));
      final normalized = map.geometry.gameToArtwork(GamePoint(128, 128));
      expect(normalized.x, closeTo(.5, 1e-9));
      expect(
        map.displayFrame.artworkToScene(normalized).x,
        closeTo(1300, 1e-9),
      );
      expect(map.tileLayout!.sceneTileExtent.width, 175.5);
    },
  );
}

const _canonicalMapIds = [
  'factory',
  'customs',
  'woods',
  'shoreline',
  'interchange',
  'thelab',
  'reserve',
  'lighthouse',
  'streetsoftarkov',
  'groundzero',
  'terminal',
  'icebreaker',
  'labyrinth',
];

Map<String, dynamic> _marker(
  String id,
  String category, {
  Map<String, dynamic> details = const {},
}) => {
  'id': id,
  'category': category,
  'name': id,
  'position': {'x': 0, 'z': 0, 'height': null},
  'details': details,
  'source': <String, dynamic>{},
};

Map<String, dynamic> _completeManifest() => preparedPackManifest(
  maps: [
    for (final source in supportedMapSources.values)
      preparedMapMetadataFixture(source),
  ],
);

PreparedMapPackLoader _manifestLoader(
  Map<String, dynamic> manifest, {
  List<String>? loaded,
}) => PreparedMapPackLoader(
  loadBytes: preparedPackBytes(manifest, requested: loaded),
);

// These independently authored fixtures exercise the public production loader
// and real Flutter picture/image decoding; they are not production fallbacks.
Map<String, dynamic> _vectorMap() => {
  'id': 'interchange',
  'name': 'Vector fixture',
  'kind': 'vector',
  'geometry': {
    'rotation': 0,
    'affine': [1, 0, 1, 32],
    'bounds': [
      [0, 0],
      [32, 32],
    ],
    'nativeZoom': null,
    'coordinateRevision': 0,
    'pinFrame': 'legacy-normalized',
    'projection': 'bounds-normalized',
  },
  'artworkFrame': {'width': 32, 'height': 32},
  'displayCrop': {'left': 0, 'top': 0, 'right': 32, 'bottom': 32},
  'layerOrder': ['overlay', 'base'],
  'floors': [
    {
      'id': 'Ground',
      'base': true,
      'manual': true,
      'exclusive': false,
      'attachedIds': [],
      'extents': [],
      'componentIds': ['base'],
      'artwork': {
        'components': [
          {
            'id': 'base',
            'type': 'vector',
            'path': 'base.vec',
            'effects': [
              {
                'type': 'drop-shadow',
                'dx': 12,
                'dy': 0,
                'sigma': 0,
                'color': '#000000',
                'sourceDeclaration': 'drop-shadow(12px 0 #000)',
              },
            ],
          },
        ],
      },
    },
    {
      'id': 'Second',
      'base': false,
      'manual': true,
      'exclusive': false,
      'attachedIds': [],
      'extents': [],
      'componentIds': ['overlay'],
      'artwork': {
        'components': [
          {
            'id': 'overlay',
            'type': 'vector',
            'path': 'overlay.vec',
            'effects': [],
          },
        ],
      },
    },
  ],
  'markers': [],
  'labels': <Object>[],
  'attribution': {'author': 'Independent fixture'},
};
Map<String, dynamic> _rasterMap() => {
  'id': 'icebreaker',
  'name': 'Raster fixture',
  'kind': 'raster',
  'geometry': {
    'rotation': 0,
    'affine': [1, 0, 1, 256],
    'bounds': [
      [0, 0],
      [512, 256],
    ],
    'nativeZoom': 0,
    'coordinateRevision': 0,
    'pinFrame': 'legacy-normalized',
    'projection': 'native-pixels',
  },
  'artworkFrame': {
    'width': 512,
    'height': 256,
    'tileStride': 256,
    'tileImageExtent': 256,
    'nativeTilePixels': 256,
  },
  'displayCrop': {'left': 0, 'top': 0, 'right': 512, 'bottom': 256},
  'floors': [
    {
      'id': 'Base',
      'base': true,
      'manual': true,
      'exclusive': true,
      'attachedIds': [],
      'extents': [],
      'artwork': {
        'tiles': [
          {'x': 0, 'y': 0, 'empty': false, 'path': 'base-0.png'},
          {'x': 1, 'y': 0, 'empty': false, 'path': 'base-1.png'},
        ],
      },
    },
    {
      'id': 'Upper',
      'base': false,
      'manual': true,
      'exclusive': true,
      'attachedIds': [],
      'extents': [
        {
          'height': [3, 5],
          'bounds': [],
        },
      ],
      'artwork': {
        'tiles': [
          {'x': 0, 'y': 0, 'empty': false, 'path': 'upper-0.png'},
        ],
      },
    },
  ],
  'markers': [],
  'labels': <Object>[],
  'attribution': {'author': 'Independent fixture'},
};
Map<String, dynamic> _calibratedRasterMap(String sourceKey) {
  final raw = Map<String, dynamic>.from(calibrationFor(sourceKey));
  final frame = raw['artworkFrame'] as Map;
  raw['displayCrop'] = {
    'left': 0,
    'top': 0,
    'right': frame['width'],
    'bottom': frame['height'],
  };
  raw['floors'] = [
    for (final floor in raw['floors'] as List)
      <String, dynamic>{
        ...floor as Map<String, Object?>,
        'extents': [],
        'artwork': {'tiles': <Object>[]},
      },
  ];
  raw['markers'] = <Object>[];
  raw['labels'] = <Object>[];
  raw['attribution'] = {'author': 'Synthetic calibration-parity fixture'};
  return raw;
}

ByteData _json(Object value) =>
    ByteData.sublistView(Uint8List.fromList(utf8.encode(jsonEncode(value))));

/// Loads scenes of [map] with synthetic artwork for fade checks.
///
/// The base floor's own vector draws opaque red over x 16..32, its attached
/// layers over x 0..16, and its raster tiles are opaque everywhere. Every
/// other floor's vector draws opaque green over row 0 only, and its tiles
/// opaque blue over their top rows, so pixels in row 16 show the base alone
/// and row 0 shows what is painted over the base, and by which kind.
class _FloorFadeScenes {
  _FloorFadeScenes(this.map) {
    final base = map.floorPolicy.base.id;
    _owner = NativeMapResourceOwner(
      PreparedMapPackLoader(
        loadBytes: (path) async {
          loaded.add(path);
          if (path.endsWith('.png')) {
            final opaque = map.tiles.any(
              (tile) => tile.path == path && tile.floorId == base,
            );
            final pixels = image.Image(width: 256, height: 256, numChannels: 4);
            if (opaque) {
              image.fill(pixels, color: image.ColorRgba8(255, 0, 0, 255));
            } else {
              image.fillRect(
                pixels,
                x1: 0,
                y1: 0,
                x2: 255,
                y2: 7,
                color: image.ColorRgba8(0, 0, 255, 255),
              );
            }
            return ByteData.sublistView(image.encodePng(pixels));
          }
          final component = map.components.singleWhere((c) => c.path == path);
          if (component.floorId != base) {
            return _vector(
              '<rect x="0" y="0" width="32" height="1" fill="#00ff00"/>',
            );
          }
          final left = component.id == base ? 16 : 0;
          return _vector(
            '<rect x="$left" y="0" width="16" height="32" fill="#ff0000"/>',
          );
        },
      ),
    );
  }

  static const baseX = 24;
  static const attachedX = 8;

  final PreparedMap map;
  final loaded = <String>[];
  late final NativeMapResourceOwner _owner;

  Iterable<String> get loadedTiles =>
      loaded.where((path) => path.endsWith('.png'));

  Future<ByteData> render(MapFloorSelection selection) async {
    final scene = (await _owner.loadScene(
      map,
      selection,
      MapViewTransform(),
      const ui.Size(32, 32),
      isCurrent: () => true,
    ))!;
    try {
      return await _render(scene, 32);
    } finally {
      scene.dispose();
    }
  }

  Future<int> baseAlpha(MapFloorSelection selection) async =>
      _rgba(await render(selection), 32, baseX, 16)[3];

  void dispose() => _owner.dispose();
}

ByteData _vector(String content) => ByteData.sublistView(
  compiler.encodeSvg(
    xml:
        '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">$content</svg>',
    debugName: 'independent-native-fixture',
    enableClippingOptimizer: false,
    enableMaskingOptimizer: false,
    enableOverdrawOptimizer: false,
  ),
);
ByteData _png({int width = 256, int red = 255}) {
  final pixels = image.Image(width: width, height: 256, numChannels: 4);
  pixels.setPixelRgba(0, 0, red, 0, 0, 255);
  return ByteData.sublistView(image.encodePng(pixels));
}

Future<ByteData> _render(NativeMapScene scene, int extent) async {
  final recorder = ui.PictureRecorder();
  scene.paint(
    ui.Canvas(recorder),
    MapViewTransform(),
    ui.Size(extent.toDouble(), extent.toDouble()),
  );
  final picture = recorder.endRecording();
  try {
    final bitmap = await picture.toImage(extent, extent);
    try {
      return (await bitmap.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    } finally {
      bitmap.dispose();
    }
  } finally {
    picture.dispose();
  }
}

List<int> _rgba(ByteData pixels, int width, int x, int y) {
  final offset = (y * width + x) * 4;
  return [
    for (var channel = 0; channel < 4; channel++)
      pixels.getUint8(offset + channel),
  ];
}
