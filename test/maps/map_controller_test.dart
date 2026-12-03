import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart'
    as compiler;

import 'package:targrid/application/map_controller.dart';
import 'package:targrid/domain/map_coordinates.dart';
import 'package:targrid/domain/settings.dart';
import 'package:targrid/maps/native_map_scene.dart';
import 'package:targrid/maps/prepared_map.dart';
import 'package:targrid/maps/prepared_map_loader.dart';

import '../support/prepared_pack_manifest.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'OR search dims hazards and keeps their outline hits; category hides both',
    () async {
      final controller = _controller(
        markers: [
          _marker('door', 'extracts', 8, 24, name: 'North Door'),
          _marker('tunnel', 'transits', 24, 24, name: 'Tunnel'),
          _marker(
            'hazard',
            'hazards',
            16,
            8,
            name: 'Minefield',
            outline: [
              {'x': 12, 'z': 4, 'height': null},
              {'x': 20, 'z': 4, 'height': null},
              {'x': 20, 'z': 12, 'height': null},
              {'x': 12, 'z': 12, 'height': null},
            ],
          ),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.setSearch(' DOOR, tunnel ');
      final visible = controller.visibleMarkers();
      expect(visible.where((m) => !m.dimmed).map((m) => m.marker.id), [
        'door',
        'tunnel',
      ]);
      final hazard = visible.singleWhere((m) => m.marker.id == 'hazard');
      expect(hazard.dimmed, isTrue);
      final inside = controller.transform.sceneToViewport(ScenePoint(13, 25));
      expect(controller.hitTestMarker(inside, radius: 1)!.marker.id, 'hazard');
      controller.setCategoryVisibility({'HazardZones': false});
      expect(controller.visibleMarkers().map((m) => m.marker.id), [
        'door',
        'tunnel',
      ]);
      expect(controller.hitTestMarker(inside, radius: 1), isNull);
      expect(controller.search, ' DOOR, tunnel ');
    },
  );

  test(
    'scav, PMC, boss, and cultist spawn toggles hide only their own markers',
    () async {
      final controller = _controller(
        markers: [
          _marker(
            'scav',
            'spawns',
            8,
            8,
            details: {
              'sides': ['scav'],
            },
          ),
          _marker(
            'pmc',
            'spawns',
            12,
            8,
            details: {
              'sides': ['pmc'],
            },
          ),
          _marker('boss', 'bosses', 16, 8, details: {'mob': 'bossTagilla'}),
          _marker(
            'cultist',
            'bosses',
            20,
            8,
            details: {'mob': 'sectantPriest'},
          ),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      List<String> visible() => [
        for (final m in controller.visibleMarkers()) m.marker.id,
      ];
      expect(visible(), ['scav', 'pmc', 'boss', 'cultist']);
      for (final (key, hidden) in [
        ('ScavSpawns', 'scav'),
        ('PmcSpawns', 'pmc'),
        ('BossSpawns', 'boss'),
        ('CultistSpawns', 'cultist'),
      ]) {
        controller.setCategoryVisibility({key: false});
        expect(visible(), [
          for (final id in ['scav', 'pmc', 'boss', 'cultist'])
            if (id != hidden) id,
        ], reason: key);
      }
    },
  );

  test(
    'quest filters AND exact trader are independent of category toggles',
    () async {
      final controller = _controller(
        markers: [
          _marker(
            'letter',
            'questItems',
            8,
            24,
            filterKey: 'QuestItems',
            details: {
              'quest': {
                'name': 'Delivery from the Past',
                'trader': {'name': 'Prapor'},
              },
            },
          ),
          _marker(
            'zone',
            'questObjectives',
            24,
            24,
            filterKey: 'QuestObjectives',
            details: {
              'quest': {
                'name': 'Delivery from the Past',
                'trader': {'name': 'Therapist'},
              },
            },
          ),
          _marker('exit', 'extracts', 16, 8),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      final questPoint = controller.visibleMarkers().first.viewportPoint;
      controller.setQuestFilters(name: 'FROM THE', trader: 'PRAPOR');
      expect(controller.visibleMarkers().map((m) => m.marker.id), [
        'letter',
        'exit',
      ]);
      controller.setCategoryVisibility({'QuestItems': false});
      expect(controller.visibleMarkers().map((m) => m.marker.id), ['exit']);
      expect(controller.hitTestMarker(questPoint), isNull);
      controller.setCategoryVisibility({});
      controller.setQuestFilters(trader: 'Prap');
      expect(controller.visibleMarkers().map((m) => m.marker.id), ['exit']);
      controller.setQuestFilters(trader: ' all ');
      expect(controller.visibleMarkers().map((m) => m.marker.id), [
        'letter',
        'zone',
        'exit',
      ]);
      controller.setQuestFilters(name: 'missing');
      expect(controller.visibleMarkers().map((m) => m.marker.id), ['exit']);
    },
  );

  test(
    'selection links only source switches and never moves the view',
    () async {
      final controller = _controller(
        markers: [
          _marker(
            'exit',
            'extracts',
            8,
            24,
            details: {
              'id': 'source-exit',
              'switches': ['source-switch'],
            },
          ),
          _marker(
            'linked',
            'switches',
            24,
            24,
            details: {'id': 'source-switch'},
          ),
          _marker(
            'reverse',
            'switches',
            24,
            8,
            details: {
              'id': 'other',
              'activates': [
                {'id': 'source-exit'},
              ],
            },
          ),
          _marker(
            'unlinked',
            'switches',
            8,
            8,
            name: 'Same exit name',
            details: {'id': 'different'},
          ),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      final before = controller.transform;
      controller.setSelectedMarker('exit');
      expect(identical(controller.transform, before), isTrue);
      expect(
        controller
            .visibleMarkers()
            .where((m) => m.linkedHighlighted)
            .map((m) => m.marker.id),
        ['linked', 'reverse'],
      );
      controller.setCategoryVisibility({'extracts': false});
      expect(
        controller.visibleMarkers().any((m) => m.linkedHighlighted),
        isFalse,
      );
      controller.setRaidHighlights({'unlinked', 'other-map-id'});
      expect(
        controller
            .visibleMarkers()
            .where((m) => m.raidHighlighted)
            .map((m) => m.marker.id),
        ['unlinked'],
      );
    },
  );
  test(
    'overflowing viewport markers retain inventory and recover after zoom',
    () async {
      const extreme = 1e306;
      final controller = _controller(
        markers: [
          _marker(
            'overflow-anchor',
            'hazards',
            extreme,
            16,
            outline: _square(15, 17),
          ),
          _marker(
            'overflow-outline',
            'switches',
            16,
            16,
            outline: [
              {'x': 15, 'z': 15, 'height': null},
              {'x': extreme, 'z': 15, 'height': null},
              {'x': 17, 'z': 17, 'height': null},
            ],
          ),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.setSelectedMarker('overflow-anchor');
      controller.setPlayerSample(GamePoint(extreme, 16));

      final inventory = controller.activeMarkers;
      final generation = controller.contentGeneration;
      final selectedBefore = controller.selectedMarkerProjection!;
      final playerBefore = controller.playerViewportPoint!;
      expect(selectedBefore.viewportPoint.x.isFinite, isTrue);
      expect(playerBefore.x.isFinite, isTrue);
      expect(selectedBefore.outline, hasLength(4));
      expect(controller.visibleMarkers().map((marker) => marker.marker.id), [
        'overflow-anchor',
        'overflow-outline',
      ]);

      controller.zoomAt(ViewportPoint(160, 160), 100);
      expect(
        (selectedBefore.scenePoint.x * controller.transform.scale).isInfinite,
        isTrue,
      );
      expect(controller.activeMarkers, same(inventory));
      expect(controller.contentGeneration, generation);
      expect(controller.selectedMarkerProjection, isNull);
      expect(controller.playerViewportPoint, isNull);
      final visible = controller.visibleMarkers();
      expect(visible.map((marker) => marker.marker.id), ['overflow-outline']);
      final safe = visible.single;
      expect(safe.viewportPoint.x, closeTo(160, 1e-9));
      expect(safe.viewportPoint.y, closeTo(160, 1e-9));
      expect(safe.outline, isEmpty);
      expect(
        controller.hitTestMarker(safe.viewportPoint)?.marker.id,
        'overflow-outline',
      );
      expect(
        controller.hitTestMarker(ViewportPoint(100, 100), radius: 1),
        isNull,
      );

      controller.fit();
      expect(controller.activeMarkers, same(inventory));
      expect(controller.contentGeneration, generation);
      final recovered = controller.selectedMarkerProjection!;
      expect(recovered.marker, same(selectedBefore.marker));
      expect(recovered.viewportPoint.x, selectedBefore.viewportPoint.x);
      expect(recovered.outline, hasLength(4));
      expect(controller.playerViewportPoint!.x, playerBefore.x);
      final restored = controller.visibleMarkers();
      expect(restored.map((marker) => marker.marker.id), [
        'overflow-anchor',
        'overflow-outline',
      ]);
      expect(restored.last.outline, hasLength(3));
      expect(
        restored.last.outline.every(
          (point) => point.x.isFinite && point.y.isFinite,
        ),
        isTrue,
      );
    },
  );

  test('selected marker projection survives an offscreen anchor and follows view transforms', () async {
    final controller = _controller(
      markers: [
        _marker(
          'exit',
          'extracts',
          8,
          24,
          outline: [
            {'x': 8, 'z': 20, 'height': null},
            {'x': 24, 'z': 20, 'height': null},
            {'x': 24, 'z': 28, 'height': null},
            {'x': 8, 'z': 28, 'height': null},
          ],
        ),
      ],
    );
    addTearDown(controller.dispose);
    controller.updateViewport(const Size(320, 320));
    await controller.initialize(selectedMapId: 'interchange');

    controller.setSelectedMarker('exit');
    final selected = controller.selectedMarkerProjection!;
    expect(selected.marker.id, 'exit');
    expect(
      selected.viewportPoint.x,
      closeTo(
        controller.transform.sceneToViewport(selected.scenePoint).x,
        1e-9,
      ),
    );
    expect(
      selected.viewportPoint.y,
      closeTo(
        controller.transform.sceneToViewport(selected.scenePoint).y,
        1e-9,
      ),
    );

    controller.panBy(-150, 0);
    final offscreen = controller.selectedMarkerProjection!;
    expect(offscreen.viewportPoint.x, lessThan(0));
    expect(
      controller.visibleMarkers(margin: 0).single.marker.id,
      'exit',
      reason:
          'The outline remains visible although the badge anchor is offscreen.',
    );
    expect(
      offscreen.viewportPoint.x,
      closeTo(
        controller.transform.sceneToViewport(offscreen.scenePoint).x,
        1e-9,
      ),
    );
    expect(
      offscreen.viewportPoint.y,
      closeTo(
        controller.transform.sceneToViewport(offscreen.scenePoint).y,
        1e-9,
      ),
    );

    controller.updateViewport(const Size(400, 300));
    await _settled(controller);
    final resized = controller.selectedMarkerProjection!;
    expect(resized.marker.id, 'exit');
    expect(
      resized.viewportPoint.x,
      closeTo(controller.transform.sceneToViewport(resized.scenePoint).x, 1e-9),
    );
    expect(
      resized.viewportPoint.y,
      closeTo(controller.transform.sceneToViewport(resized.scenePoint).y, 1e-9),
    );
    controller.setSearch('not this marker');
    final dimmed = controller.selectedMarkerProjection!;
    expect(dimmed.marker.id, 'exit');
    expect(dimmed.dimmed, isTrue);
  });

  test('ineligible or replaced selected markers clear with linked highlights immediately', () async {
    Future<MapController> selectedController() async {
      final controller = _controller(
        markers: [
          _marker(
            'quest-exit',
            'extracts',
            8,
            24,
            filterKey: 'QuestItems',
            details: {
              'id': 'source-exit',
              'switches': ['source-switch'],
              'quest': {
                'name': 'Delivery',
                'trader': {'name': 'Prapor'},
              },
            },
          )..['floorId'] = 'Upper',
          _marker(
            'linked-switch',
            'switches',
            24,
            24,
            details: {'id': 'source-switch'},
          ),
        ],
      );
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.toggleFloor('Upper');
      controller.setSelectedMarker('quest-exit');
      expect(controller.selectedMarkerProjection, isNotNull);
      expect(
        controller.visibleMarkers().where((m) => m.linkedHighlighted),
        isNotEmpty,
      );
      return controller;
    }

    Future<void> expectSynchronousClear(
      void Function(MapController) invalidate,
      void Function(MapController) reverse,
    ) async {
      final controller = await selectedController();
      addTearDown(controller.dispose);
      var notifications = 0;
      var inconsistentNotification = false;
      controller.addListener(() {
        notifications++;
        if (controller.selectedMarkerProjection != null ||
            controller.visibleMarkers().any((m) => m.linkedHighlighted)) {
          inconsistentNotification = true;
        }
      });
      invalidate(controller);
      expect(controller.selectedMarkerProjection, isNull);
      expect(
        controller.visibleMarkers().any((m) => m.linkedHighlighted),
        isFalse,
      );
      expect(notifications, greaterThan(0));
      expect(inconsistentNotification, isFalse);
      reverse(controller);
      expect(controller.selectedMarkerProjection, isNull);
      expect(
        controller.visibleMarkers().any((m) => m.linkedHighlighted),
        isFalse,
      );
    }

    await expectSynchronousClear(
      (controller) => controller.setCategoryVisibility({'QuestItems': false}),
      (controller) => controller.setCategoryVisibility({}),
    );
    await expectSynchronousClear(
      (controller) => controller.setQuestFilters(name: 'missing'),
      (controller) => controller.setQuestFilters(name: ''),
    );
    await expectSynchronousClear(
      (controller) => controller.toggleFloor('Upper'),
      (controller) => controller.toggleFloor('Upper'),
    );

    final controller = await selectedController();
    addTearDown(controller.dispose);
    await controller.selectPersistedMap('icebreaker');
    expect(controller.selectedMarkerProjection, isNull);
    await controller.selectPersistedMap('interchange');
    expect(controller.selectedMarkerProjection, isNull);

    controller.setSelectedMarker('quest-exit');
    expect(controller.selectedMarkerProjection, isNotNull);
    await controller.initialize(selectedMapId: 'interchange');
    expect(controller.selectedMarkerProjection, isNull);
  });

  test(
    'marker inventory replacement is structural, coherent, and view preserving',
    () async {
      var artworkLoads = 0;
      final controller = _controller(
        artwork: (path) async {
          artworkLoads++;
          return _picture();
        },
        markers: [_marker('old', 'extracts', 8, 24, name: 'Old exit')],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.zoomAt(ViewportPoint(100, 100), 1.5);
      controller.panBy(13, -7);
      controller.toggleFloor('Upper');
      controller.setCategoryVisibility({'old-filter': false});
      controller.setSelectedMarker('old');
      final beforeTransform = controller.transform;
      final beforeFloor = controller.floorSelection;
      final beforeScene = controller.scene;
      final beforeArtworkLoads = artworkLoads;
      final generation = controller.contentGeneration;
      final markers = _published(controller, {
        'interchange': [
          _snapshotMarker(
            id: 'new',
            category: 'switches',
            filterKey: 'new-filter',
            name: 'New switch',
            x: 12,
            z: 20,
            details: {'id': 'new'},
          ),
        ],
        'icebreaker': const [],
      });

      controller.publishMarkers(markers, changed: true);
      expect(controller.contentGeneration, generation + 1);
      expect(controller.selectedMarkerProjection, isNull);
      expect(controller.visibleMarkers().map((marker) => marker.marker.id), [
        'new',
      ]);
      expect(controller.applicableCategories, contains('new-filter'));
      expect(controller.applicableCategories, isNot(contains('old-filter')));
      expect(controller.transform.scale, beforeTransform.scale);
      expect(controller.transform.translationX, beforeTransform.translationX);
      expect(controller.transform.translationY, beforeTransform.translationY);
      expect(controller.floorSelection, same(beforeFloor));
      expect(controller.scene, same(beforeScene));
      expect(artworkLoads, beforeArtworkLoads);
      final newPoint = controller.visibleMarkers().single.viewportPoint;
      expect(controller.hitTestMarker(newPoint)?.marker.id, 'new');

      controller.setSelectedMarker('new');
      controller.publishMarkers(markers, changed: false);
      expect(controller.selectedMarkerProjection?.marker.id, 'new');
      expect(controller.contentGeneration, generation + 1);
      expect(artworkLoads, beforeArtworkLoads);

      controller.publishMarkers(null, changed: true);
      expect(controller.contentGeneration, generation + 2);
      expect(controller.selectedMarkerProjection, isNull);
      expect(controller.visibleMarkers().map((marker) => marker.marker.id), [
        'old',
      ]);
      expect(controller.transform.scale, beforeTransform.scale);
      expect(controller.floorSelection, same(beforeFloor));
    },
  );

  test('search matches unknown detail facts of published markers', () async {
    final controller = _controller(
      markers: [_marker('retained', 'extracts', 8, 24)],
    );
    addTearDown(controller.dispose);
    controller.updateViewport(const Size(320, 320));
    await controller.initialize(selectedMapId: 'interchange');
    final candidate = _published(controller, {
      'interchange': [
        _snapshotMarker(
          id: 'searchable',
          category: 'switches',
          filterKey: 'Switches',
          name: 'Searchable switch',
          x: 12,
          z: 20,
          details: {'unknownSearchFact': 'Beacon of Truth'},
        ),
      ],
      'icebreaker': const [],
    });
    controller.publishMarkers(candidate, changed: true);

    controller.setSearch('beacon of truth');
    expect(
      controller
          .visibleMarkers()
          .where((marker) => !marker.dimmed)
          .map((marker) => marker.marker.id),
      ['searchable'],
    );
    controller.setSearch('absent phrase');
    expect(
      controller.visibleMarkers().where((marker) => !marker.dimmed),
      isEmpty,
    );
  });

  test(
    'player center preserves scale and world heading uses existing geometry',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      final generation = controller.contentGeneration;
      controller.zoomAt(ViewportPoint(100, 100), 2);
      controller.panBy(20, 40);
      controller.setPlayerSample(GamePoint(8, 24), forwardX: 1, forwardZ: 1);
      expect(controller.playerSceneDirection!.x, closeTo(1, 1e-9));
      expect(controller.playerSceneDirection!.y, closeTo(-1, 1e-9));
      final scale = controller.transform.scale;
      controller.centerOnPlayer();
      expect(controller.transform.scale, scale);
      expect(controller.playerViewportPoint!.x, closeTo(160, 1e-9));
      expect(controller.playerViewportPoint!.y, closeTo(160, 1e-9));
      controller.toggleFloor('Upper');
      controller.setSearch('test');
      controller.setCategoryVisibility({'Switches': false});
      controller.updateViewport(const Size(400, 300));
      expect(controller.contentGeneration, generation);
      await _settled(controller);
      var changes = 0;
      controller.addListener(() => changes++);
      controller.setPlayerSample(GamePoint(8, 24), forwardX: 1, forwardZ: 1);
      controller.setRaidHighlights({});
      expect(changes, 0);
      await controller.selectPersistedMap('icebreaker');
      expect(controller.contentGeneration, generation + 1);
      expect(controller.playerPosition, isNull);
    },
  );

  test(
    'quarter-turn map projects game forward X upward without glyph offsets',
    () async {
      final controller = _controller(rotation: 90);
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.setPlayerSample(GamePoint(16, 16), forwardX: 1, forwardZ: 0);
      expect(controller.playerSceneDirection!.x, closeTo(0, 1e-9));
      expect(controller.playerSceneDirection!.y, closeTo(-1, 1e-9));
    },
  );

  group('player position before map binding', () {
    late Completer<void> allowPack;
    late List<String> requestedArt;
    late MapController controller;

    setUp(() {
      allowPack = Completer<void>();
      requestedArt = [];
      final loadBytes = preparedPackBytes(
        preparedPackManifest(
          maps: [
            _map(
              'icebreaker',
              exclusive: true,
              labels: [
                _label('Roof', 24, 8, ['Upper']),
              ],
            ),
            _map('reserve', exclusive: true),
          ],
        ),
        other: (path) async {
          requestedArt.add(path.split('/').last);
          return _picture();
        },
      );
      controller = _controllerFor((path) async {
        if (path.endsWith('/manifest.json')) await allowPack.future;
        return loadBytes(path);
      });
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
    });

    test(
      'latest position during load determines the first artwork demand',
      () async {
        final opening = controller.initialize(selectedMapId: 'icebreaker');
        controller.setPlayerSample(GamePoint(8, 24, height: 0));
        controller.setPlayerSample(GamePoint(8, 24, height: 4));
        allowPack.complete();
        await opening;

        expect(requestedArt, ['icebreaker-upper.vec']);
        expect(controller.scene!.selection.visibleLayerIds, ['Upper']);
      },
    );

    test('Auto preserves the scene and projections for another sample on the same floor', () async {
      final opening = controller.initialize(selectedMapId: 'icebreaker');
      controller.setPlayerSample(GamePoint(8, 24, height: 4));
      allowPack.complete();
      await opening;
      controller.setSelectedMarker('upper');
      final scene = controller.scene!;
      final markers = controller.visibleMarkers();
      final labels = controller.visiblePlaceLabels();
      expect(labels.single.label.text, 'Roof');

      controller.setPlayerSample(GamePoint(9, 24, height: 4));

      expect(controller.playerPosition?.x, 9);
      expect(controller.floorState!.autoFollowing, isTrue);
      expect(controller.floorState!.playerFloor?.id, 'Upper');
      expect(controller.scene, same(scene));
      expect(controller.visibleMarkers(), same(markers));
      expect(controller.visiblePlaceLabels(), same(labels));
      expect(controller.selectedMarkerProjection?.marker.id, 'upper');
    });

    test('switching maps before bind clears the pending position', () async {
      final opening = controller.initialize(selectedMapId: 'icebreaker');
      controller.setPlayerSample(GamePoint(8, 24, height: 4));
      // The same position would resolve to Upper on Reserve.
      await controller.selectPersistedMap('reserve');
      allowPack.complete();
      await opening;

      expect(requestedArt, ['reserve-base.vec']);
      expect(controller.playerPosition, isNull);
      expect(controller.floorState!.playerFloor, isNull);
    });

    test('clearing the pending position prevents an earlier replay', () async {
      final opening = controller.initialize(selectedMapId: 'icebreaker');
      controller.setPlayerSample(GamePoint(8, 24, height: 4));
      controller.setPlayerSample(null);
      allowPack.complete();
      await opening;

      expect(requestedArt, ['icebreaker-base.vec']);
      expect(controller.floorState!.playerFloor, isNull);
    });
  });

  test('reinitializing resets selection without enabling Auto', () async {
    final controller = _controller();
    addTearDown(controller.dispose);
    await controller.initialize(selectedMapId: 'icebreaker');
    controller.showOnlyFloor('Upper');

    final reopening = controller.initialize(selectedMapId: 'icebreaker');
    controller.setPlayerSample(GamePoint(8, 24, height: 4));
    await reopening;

    expect(controller.automaticFloorFollowing, isFalse);
    expect(controller.floorState!.playerFloor?.id, 'Upper');
    expect(controller.floorSelection!.visibleLayerIds, ['Base']);
  });

  test(
    'floor status changes leave the scene and selected marker in place',
    () async {
      final controller = _controller(
        labels: [
          _label('Hall', 8, 24, ['Base']),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'icebreaker');
      controller.setSelectedMarker('unknown');
      final scene = controller.scene!;
      final markers = controller.visibleMarkers();
      final labels = controller.visiblePlaceLabels();

      controller.setAutomaticFloorFollowing(false);
      controller.setPlayerSample(GamePoint(8, 24, height: 4));

      expect(controller.floorState!.playerFloor?.id, 'Upper');
      expect(controller.scene, same(scene));
      expect(controller.visibleMarkers(), same(markers));
      expect(controller.visiblePlaceLabels(), same(labels));
      expect(controller.selectedMarkerProjection?.marker.id, 'unknown');
    },
  );

  test(
    'manual floors disable follow until explicit reenable; unknown is not zero',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'icebreaker');
      controller.setPlayerSample(GamePoint(8, 24, height: 3));
      expect(controller.floorSelection!.selectedOverlayIds, {'Upper'});
      controller.toggleFloor('Upper');
      expect(controller.automaticFloorFollowing, isFalse);
      controller.setPlayerSample(GamePoint(9, 24, height: 4));
      expect(controller.floorSelection!.selectedOverlayIds, isEmpty);
      controller.setAutomaticFloorFollowing(true);
      expect(controller.floorSelection!.selectedOverlayIds, {'Upper'});
      controller.setPlayerSample(GamePoint(10, 24));
      expect(controller.floorSelection!.selectedOverlayIds, {'Upper'});
      controller.setPlayerSample(GamePoint(10, 24, height: 0));
      expect(controller.floorSelection!.selectedOverlayIds, isEmpty);
      await controller.selectPersistedMap('interchange');
      expect(controller.automaticFloorSupported, isFalse);
    },
  );

  test(
    'a manual single-floor choice stays put until Auto is re-enabled',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      await controller.initialize(selectedMapId: 'icebreaker');
      controller.setPlayerSample(GamePoint(8, 24, height: 3));
      expect(controller.floorState!.playerFloor?.id, 'Upper');
      final choices = <Set<String>>[];
      controller.addListener(
        () => choices.add(controller.floorSelection!.selectedOverlayIds),
      );

      controller.showOnlyFloor('Base');
      expect(choices, isNotEmpty);
      expect(choices, everyElement(isEmpty));
      expect(controller.floorState!.playerFloor?.id, 'Upper');
      expect(controller.automaticFloorFollowing, isFalse);
      controller.setPlayerSample(GamePoint(9, 24, height: 4));
      expect(controller.floorSelection!.visibleLayerIds, ['Base']);
      controller.setAutomaticFloorFollowing(true);
      expect(controller.floorSelection!.visibleLayerIds, ['Upper']);
    },
  );

  test('new pin intents reject artwork padding without altering old pin projection', () async {
    final controller = _controller();
    addTearDown(controller.dispose);
    controller.updateViewport(const Size(320, 320));
    await controller.initialize(selectedMapId: 'interchange');
    expect(controller.pinCreationAt(ViewportPoint(0, 0)), isNull);
    final pin = controller.pinCreationAt(ViewportPoint(160, 160))!;
    expect(pin.mapId, 'interchange');
    expect(pin.point.x, closeTo(.5, 1e-9));
    expect(pin.point.y, closeTo(.5, 1e-9));
    expect(pin.frame.revision, 0);
    expect(controller.pinAt(ViewportPoint(0, 0)), isNotNull);
  });

  test('viewport framing: untouched maps refit after resize', () async {
    final controller = _controller();
    addTearDown(controller.dispose);
    controller.updateViewport(const Size(320, 320));
    await controller.initialize(selectedMapId: 'interchange');
    controller.updateViewport(const Size(640, 480));
    await _settled(controller);
    final topLeft = controller.transform.sceneToViewport(ScenePoint(0, 0));
    final bottomRight = controller.transform.sceneToViewport(
      ScenePoint(32, 32),
    );
    expect(topLeft.x, closeTo(104, 1e-9));
    expect(topLeft.y, closeTo(24, 1e-9));
    expect(bottomRight.x, closeTo(536, 1e-9));
    expect(bottomRight.y, closeTo(456, 1e-9));
    final marker = controller.visibleMarkers().single;
    expect(marker.viewportPoint.x, closeTo(212, 1e-9));
    expect(marker.viewportPoint.y, closeTo(132, 1e-9));
    expect(
      controller.hitTestMarker(ViewportPoint(212, 132))!.marker.id,
      'unknown',
    );
    expect(controller.hitTestMarker(ViewportPoint(92, 92)), isNull);
  });

  test(
    'viewport framing: untouched revisited maps fit the current viewport',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      await controller.selectPersistedMap('icebreaker');
      controller.updateViewport(const Size(640, 480));
      await _settled(controller);
      await controller.selectPersistedMap('interchange');
      final center = controller.transform.sceneToViewport(ScenePoint(16, 16));
      final bottomRight = controller.transform.sceneToViewport(
        ScenePoint(32, 32),
      );
      expect(center.x, closeTo(320, 1e-9));
      expect(center.y, closeTo(240, 1e-9));
      expect(bottomRight.x, closeTo(536, 1e-9));
      expect(bottomRight.y, closeTo(456, 1e-9));
    },
  );

  test(
    'viewport framing: Fit map restores automatic fitting after a gesture',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.panBy(37, -12);
      controller.zoomAt(ViewportPoint(120, 100), 1.5);
      controller.fit();
      controller.updateViewport(const Size(640, 480));
      await _settled(controller);
      final center = controller.transform.sceneToViewport(ScenePoint(16, 16));
      final bottomRight = controller.transform.sceneToViewport(
        ScenePoint(32, 32),
      );
      expect(center.x, closeTo(320, 1e-9));
      expect(center.y, closeTo(240, 1e-9));
      expect(bottomRight.x, closeTo(536, 1e-9));
      expect(bottomRight.y, closeTo(456, 1e-9));
    },
  );

  for (final gesture in ['pan', 'zoom']) {
    test(
      'viewport framing: deliberate $gesture survives resize and revisit',
      () async {
        final controller = _controller();
        addTearDown(controller.dispose);
        controller.updateViewport(const Size(320, 320));
        await controller.initialize(selectedMapId: 'interchange');
        if (gesture == 'pan') {
          controller.panBy(37, -12);
        } else {
          controller.zoomAt(ViewportPoint(120, 100), 1.5);
        }
        final before = controller.transform;
        controller.updateViewport(const Size(640, 480));
        await _settled(controller);
        expect(controller.transform.scale, before.scale);
        expect(controller.transform.translationX, before.translationX);
        expect(controller.transform.translationY, before.translationY);
        await controller.selectPersistedMap('icebreaker');
        controller.updateViewport(const Size(800, 600));
        await _settled(controller);
        await controller.selectPersistedMap('interchange');
        expect(controller.transform.scale, before.scale);
        expect(controller.transform.translationX, before.translationX);
        expect(controller.transform.translationY, before.translationY);
      },
    );
  }

  test('late A cannot publish after authoritative B selection', () async {
    final entered = Completer<void>();
    final lateA = Completer<ByteData>();
    final controller = _controller(
      artwork: (path) async {
        if (path.endsWith('interchange-base.vec')) {
          if (!entered.isCompleted) entered.complete();
          return lateA.future;
        }
        return _picture();
      },
    );
    addTearDown(controller.dispose);
    controller.updateViewport(const Size(320, 320));
    final initial = controller.initialize(selectedMapId: 'interchange');
    await entered.future;
    await controller.selectPersistedMap('icebreaker');
    expect(controller.selectedMapId, 'icebreaker');
    expect(controller.scene!.map.id, 'icebreaker');
    lateA.complete(_picture());
    await initial;
    expect(controller.scene!.map.id, 'icebreaker');
    expect(controller.resources.retainedResourceCount, 1);
    expect(controller.loading, isFalse);
  });

  test(
    'hidden floor art and marker hits disappear before late decode returns',
    () async {
      final entered = Completer<void>();
      final lateUpper = Completer<ByteData>();
      final controller = _controller(
        artwork: (path) async {
          if (path.endsWith('interchange-upper.vec')) {
            if (!entered.isCompleted) entered.complete();
            return lateUpper.future;
          }
          return _picture();
        },
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      expect(controller.visibleMarkers().map((m) => m.marker.id), ['unknown']);
      controller.toggleFloor('Upper');
      await entered.future;
      final upperPoint = controller
          .visibleMarkers()
          .singleWhere((m) => m.marker.id == 'upper')
          .viewportPoint;
      expect(controller.hitTestMarker(upperPoint)!.marker.id, 'upper');
      controller.toggleFloor('Upper');
      expect(
        controller.visibleMarkers().any((m) => m.marker.id == 'upper'),
        isFalse,
      );
      expect(controller.hitTestMarker(upperPoint), isNull);
      await _settled(controller);
      lateUpper.complete(_picture());
      await Future<void>.delayed(Duration.zero);
      expect(controller.floorSelection!.selectedOverlayIds, isEmpty);
      expect(controller.scene!.selection.selectedOverlayIds, isEmpty);
    },
  );

  test(
    'dispose fences late completion and emits no shutdown notification',
    () async {
      final entered = Completer<void>();
      final gate = Completer<ByteData>();
      final controller = _controller(
        artwork: (_) {
          if (!entered.isCompleted) entered.complete();
          return gate.future;
        },
      );
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.updateViewport(const Size(320, 320));
      final initial = controller.initialize(selectedMapId: 'interchange');
      await entered.future;
      final beforeDispose = notifications;
      controller.dispose();
      gate.complete(_picture());
      await initial;
      expect(notifications, beforeDispose);
      expect(controller.scene, isNull);
      expect(controller.resources.accountedBytes, 0);
      expect(controller.resources.retainedResourceCount, 0);
    },
  );

  test(
    'failed new map cannot display previous-good art under its identity',
    () async {
      final controller = _controller(
        artwork: (path) async => path.contains('icebreaker')
            ? ByteData.sublistView(Uint8List.fromList([1, 2, 3]))
            : _picture(),
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      final previous = controller.scene!;
      final switching = controller.selectPersistedMap('icebreaker');
      expect(controller.scene, isNull);
      expect(previous.isDisposed, isTrue);
      await switching;
      expect(controller.selectedMapId, 'icebreaker');
      expect(controller.preparedMap!.id, 'icebreaker');
      expect(controller.scene, isNull);
      expect(controller.error, isNotNull);
      expect(controller.packLoadFailure, isNull);
    },
  );

  test(
    'unbundled selection is honest and per-map transforms survive revisits',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      controller.panBy(37, -12);
      controller.zoomAt(ViewportPoint(120, 100), 1.5);
      final view = controller.transform;
      await controller.selectPersistedMap('icebreaker');
      await controller.selectPersistedMap('interchange');
      expect(controller.transform.scale, view.scale);
      expect(controller.transform.translationX, view.translationX);
      expect(controller.transform.translationY, view.translationY);
      // A complete pack carries every supported map, so the unbundled case is
      // an id the pack does not list.
      await controller.selectPersistedMap('retired-map');
      expect(controller.selectedMapId, 'retired-map');
      expect(controller.unavailable, isTrue);
      expect(controller.packLoadFailure, isNull);
      expect(controller.preparedMap, isNull);
      expect(controller.scene, isNull);
      expect(controller.visibleMarkers(), isEmpty);
    },
  );

  test('topmost equal-distance badge wins while nearest and inclusive radius remain', () async {
    final coincident = _controller(
      markers: [
        _marker(
          'generic-scav',
          'spawns',
          16,
          16,
          details: {
            'sides': ['scav'],
          },
        ),
        _marker(
          'named-boss',
          'bosses',
          16,
          16,
          details: {'mob': 'bossTagilla'},
        ),
      ],
    );
    addTearDown(coincident.dispose);
    coincident.updateViewport(const Size(320, 320));
    await coincident.initialize(selectedMapId: 'interchange');
    final coincidentPoint = coincident.visibleMarkers().first.viewportPoint;
    expect(coincident.hitTestMarker(coincidentPoint)!.marker.id, 'named-boss');

    final tied = _controller(
      markers: [
        _marker('left-switch', 'switches', 8, 16),
        _marker('right-extract', 'extracts', 24, 16),
      ],
    );
    addTearDown(tied.dispose);
    tied.updateViewport(const Size(320, 320));
    await tied.initialize(selectedMapId: 'interchange');
    final tiedMarkers = tied.visibleMarkers();
    final tiePoint = ViewportPoint(
      (tiedMarkers[0].viewportPoint.x + tiedMarkers[1].viewportPoint.x) / 2,
      (tiedMarkers[0].viewportPoint.y + tiedMarkers[1].viewportPoint.y) / 2,
    );
    expect(
      tied.hitTestMarker(tiePoint, radius: 100)!.marker.id,
      'right-extract',
    );

    final ordered = _controller(
      markers: [
        _marker('closer', 'switches', 16, 16),
        _marker('later-but-farther', 'extracts', 17, 16),
      ],
    );
    addTearDown(ordered.dispose);
    ordered.updateViewport(const Size(320, 320));
    await ordered.initialize(selectedMapId: 'interchange');
    final orderedMarkers = ordered.visibleMarkers();
    final anchor = orderedMarkers.first.viewportPoint;
    expect(
      ordered
          .hitTestMarker(ViewportPoint(anchor.x + 3, anchor.y), radius: 18)!
          .marker
          .id,
      'closer',
    );
    final boundary = _controller(
      markers: [_marker('boundary', 'switches', 16, 16)],
    );
    addTearDown(boundary.dispose);
    boundary.updateViewport(const Size(320, 320));
    await boundary.initialize(selectedMapId: 'interchange');
    final boundaryPoint = boundary.visibleMarkers().single.viewportPoint;
    expect(
      boundary
          .hitTestMarker(
            ViewportPoint(boundaryPoint.x + 18, boundaryPoint.y),
            radius: 18,
          )!
          .marker
          .id,
      'boundary',
    );
    expect(
      boundary.hitTestMarker(
        ViewportPoint(boundaryPoint.x + 18.01, boundaryPoint.y),
        radius: 18,
      ),
      isNull,
    );
    ordered.setCategoryVisibility({'Extracts': false});
    expect(
      ordered
          .hitTestMarker(ViewportPoint(anchor.x + 3, anchor.y), radius: 18)!
          .marker
          .id,
      'closer',
    );
  });

  test(
    'spatial marker floors govern paint and hits independently of Auto',
    () async {
      Map<String, dynamic> marker(String id, int coordinate, {String? floor}) =>
          {
            'id': id,
            'name': id,
            'category': 'extracts',
            'position': {'x': coordinate, 'z': coordinate, 'height': 4},
            'floorId': ?floor,
            'details': <String, Object?>{},
            'source': {'url': 'fixture'},
          };
      final reserve = _map(
        'reserve',
        markers: [
          marker('inside', 4),
          marker('outside', 26),
          marker('explicit', 11, floor: 'Base'),
        ],
      );
      final floors = (reserve['floors'] as List).cast<Map>();
      for (final floor in floors) {
        floor['exclusive'] = true;
      }
      final upper = floors[1];
      upper['extents'] = [
        {
          'height': [3, 5],
          'bounds': [
            [0, 0, 16, 16],
          ],
        },
      ];
      final controller = _controllerFor(
        preparedPackBytes(
          preparedPackManifest(maps: [reserve]),
          other: (path) async => _picture(),
        ),
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'reserve');
      Iterable<String> visibleIds() =>
          controller.visibleMarkers().map((projection) => projection.marker.id);
      expect(visibleIds(), unorderedEquals(['outside', 'explicit']));
      final outside = controller
          .visibleMarkers()
          .singleWhere((projection) => projection.marker.id == 'outside')
          .viewportPoint;
      expect(controller.hitTestMarker(outside)?.marker.id, 'outside');

      controller.toggleFloor('Upper');
      expect(controller.automaticFloorFollowing, isFalse);
      expect(visibleIds(), ['inside']);
      expect(controller.hitTestMarker(outside), isNull);
      final anchor = controller
          .visibleMarkers()
          .singleWhere((projection) => projection.marker.id == 'inside')
          .viewportPoint;
      expect(controller.hitTestMarker(anchor)?.marker.id, 'inside');
      controller.toggleFloor('Upper');
      expect(visibleIds(), unorderedEquals(['outside', 'explicit']));
      expect(controller.hitTestMarker(anchor), isNull);
    },
  );

  test('bundled Shoreline keeps Climber’s Trail on ground and indoor exits underground', () async {
    const climbersTrail = 'extracts:f7da3681df4ae3bd7b3d5ba0e0f960dc1722d23f:0';
    const adminBasement = 'extracts:3475b9df1bf661d3c746ff1a1a8493bae828b939:0';
    const labyrinthTransit = 'transits:43:0';
    const exits = {climbersTrail, adminBasement, labyrinthTransit};
    final controller = _controllerFor(
      (path) async => ByteData.sublistView(await File(path).readAsBytes()),
    );
    addTearDown(controller.dispose);
    controller.updateViewport(const Size(960, 720));
    await controller.initialize(selectedMapId: 'shoreline');
    controller.setRaidHighlights(exits);

    Set<String> visibleExits() => controller
        .visibleMarkers()
        .map((projection) => projection.marker.id)
        .where(exits.contains)
        .toSet();
    Set<String> matchedExits() => controller.raidMatchedMarkers
        .map((projection) => projection.marker.id)
        .toSet();

    controller.setPlayerSample(GamePoint(-214.3, -361.8, height: -4));
    expect(controller.automaticFloorFollowing, isTrue);
    expect(controller.selectedOverlayFloorIds, isEmpty);
    expect(visibleExits(), {climbersTrail});
    expect(matchedExits(), {climbersTrail});

    controller.setPlayerSample(GamePoint(-256.87, -149.78, height: -7.71));
    expect(controller.selectedOverlayFloorIds, {'Underground_Level'});
    expect(visibleExits(), exits);
    expect(matchedExits(), exits);
  });

  test(
    'category/floor query and hit logic share cached viewport projections',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      final first = controller.visibleMarkers();
      expect(identical(first, controller.visibleMarkers()), isTrue);
      expect(first.single.marker.position.height, isNull);
      expect(
        controller.hitTestMarker(first.single.viewportPoint)!.marker.id,
        'unknown',
      );
      controller.setCategoryVisibility({'Switches': false});
      expect(controller.visibleMarkers(), isEmpty);
      expect(controller.hitTestMarker(first.single.viewportPoint), isNull);
      controller.setCategoryVisibility({});
      final anchor = controller.visibleMarkers().single.viewportPoint;
      controller.zoomAt(anchor, 2);
      final zoomed = controller.visibleMarkers().single.viewportPoint;
      expect(zoomed.x, closeTo(anchor.x, 1e-9));
      expect(zoomed.y, closeTo(anchor.y, 1e-9));
      expect(
        controller
            .hitTestMarker(ViewportPoint(anchor.x + 17, anchor.y))!
            .marker
            .id,
        'unknown',
      );
      expect(
        controller.hitTestMarker(ViewportPoint(anchor.x + 19, anchor.y)),
        isNull,
      );
      controller.setPlayerSample(GamePoint(0, 0, height: 4));
      expect(controller.floorSelection!.selectedOverlayIds, isEmpty);
      await controller.selectPersistedMap('icebreaker');
      controller.setPlayerSample(GamePoint(0, 0, height: 3));
      expect(controller.floorSelection!.selectedOverlayIds, {'Upper'});
      controller.setPlayerSample(GamePoint(0, 0, height: 5));
      expect(controller.floorSelection!.selectedOverlayIds, isEmpty);
    },
  );

  test(
    'finite pins with overflowing projections are skipped unchanged',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      // 1e308 overflows the legacy inverse; 1e306 reaches viewport scaling.
      for (final magnitude in [1e308, 1e306]) {
        for (final coordinate in [magnitude, -magnitude]) {
          for (final xAxis in [true, false]) {
            final pin = CustomPin(
              id: 'overflow',
              mapId: 'interchange',
              x: xAxis ? coordinate : .5,
              y: xAxis ? .5 : coordinate,
              frame: 'legacy-normalized',
              frameRevision: 0,
              label: 'Still editable',
              updatedAt: DateTime.utc(2026),
            );
            pin.validate();
            expect(controller.projectPin(pin), isNull);
            expect(pin.x, xAxis ? coordinate : .5);
            expect(pin.y, xAxis ? .5 : coordinate);
            expect(pin.frame, 'legacy-normalized');
            expect(pin.frameRevision, 0);
          }
        }
      }
    },
  );

  test(
    'legacy off-map pins round trip without frame conversion or clamping',
    () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      final pin = CustomPin(
        id: 'off-map',
        mapId: 'interchange',
        x: -.2,
        y: 1.5,
        frame: 'legacy-normalized',
        frameRevision: 0,
        label: 'Off map',
        updatedAt: DateTime.utc(2026),
      );
      final projected = controller.projectPin(pin)!;
      expect(projected.x, closeTo(-30.4, 1e-9));
      expect(projected.y, closeTo(-112, 1e-9));
      final stored = controller.pinAt(projected)!;
      expect(stored.point.x, closeTo(-.2, 1e-9));
      expect(stored.point.y, closeTo(1.5, 1e-9));
      expect(stored.frame, MapCoordinateFrame.legacyNormalized);
      controller.panBy(10, 20);
      final moved = controller.projectPin(pin)!;
      expect(moved.x, closeTo(projected.x + 10, 1e-9));
      expect(moved.y, closeTo(projected.y + 20, 1e-9));
      expect(pin.x, -.2);
      expect(pin.y, 1.5);
      expect(pin.frameRevision, 0);
    },
  );

  test('unsupported pack format surfaces as the map load error', () async {
    final manifest = preparedPackManifest()..['vectorCodecFormat'] = 2;
    final controller = _controllerFor(preparedPackBytes(manifest));
    addTearDown(controller.dispose);
    await controller.initialize(selectedMapId: 'interchange');
    expect(
      controller.error,
      contains(unsupportedVectorFormatMessage(2, preparedVectorCodecFormat)),
    );
    expect(controller.preparedMap, isNull);
  });

  test('pack load failure survives selection and clears on success', () async {
    final failure = StateError('synthetic pack failure');
    final loader = _RetryPackLoader(
      preparedPackBytes(preparedPackManifest()),
      failure,
    );
    final controller = MapController(
      loader: loader,
      resources: NativeMapResourceOwner(loader),
    );
    addTearDown(controller.dispose);

    await controller.initialize(selectedMapId: 'interchange');
    expect(controller.packLoadFailure, same(failure));
    expect(controller.error, contains('synthetic pack failure'));
    await controller.selectPersistedMap('woods');
    expect(controller.packLoadFailure, same(failure));

    loader.fail = false;
    await controller.initialize(selectedMapId: 'interchange');
    expect(controller.pack, isNotNull);
    expect(controller.packLoadFailure, isNull);
  });

  test('broken active pack surfaces as the map load error', () async {
    final controller = _controllerFor((path) async {
      if (path.endsWith('active.json')) {
        return preparedJsonBytes({
          'schemaVersion': 1,
          'version': 'broken',
          'manifest': 'versions/broken/manifest.json',
        });
      }
      return ByteData.sublistView(Uint8List.fromList(utf8.encode('{')));
    });
    addTearDown(controller.dispose);
    await controller.initialize(selectedMapId: 'interchange');
    expect(controller.error, startsWith('Map list could not be opened: '));
    expect(controller.preparedMap, isNull);
  });

  test('selected replacement keeps its old map and scene until the winning file demand is ready', () async {
    final reading = Completer<void>();
    final release = Completer<void>();
    var fileReads = 0;
    final controller = _controller(
      artwork: (path) async {
        if (path.startsWith('local-map-art/')) {
          fileReads++;
          if (!reading.isCompleted) reading.complete();
          await release.future;
        }
        return _picture();
      },
    );
    addTearDown(controller.dispose);
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    controller.updateViewport(const Size(320, 320));
    await controller.initialize(selectedMapId: 'interchange');
    final settled = Completer<void>();
    controller.addListener(() {
      if (controller.scene != null &&
          !controller.loading &&
          !settled.isCompleted) {
        settled.complete();
      }
    });
    controller.toggleFloor('Upper');
    controller.panBy(12, 4);
    await settled.future;
    final oldMap = controller.preparedMap!;
    final oldScene = controller.scene!;
    final transform = controller.transform;
    final local = PreparedMap.fromJson(
      jsonDecode(jsonEncode(_map('interchange'))) as Map<String, dynamic>,
      assetRoot: 'local-map-art/interchange/new/',
    );
    final changing = controller.replaceArtwork(local);
    await Future.any([
      reading.future,
      changing.then<void>(
        (_) => fail('Replacement finished before requesting its artwork'),
      ),
    ]);
    expect(controller.preparedMap, same(oldMap));
    expect(controller.scene, same(oldScene));
    release.complete();
    expect(await changing, isTrue);
    expect(fileReads, 2);
    expect(controller.preparedMap, same(local));
    expect(controller.scene!.map, same(local));
    expect(controller.floorSelection!.selectedOverlayIds, {'Upper'});
    expect(controller.transform, same(transform));
    final point = GamePoint(8, 24);
    expect(local.gameToScene(point).x, oldMap.gameToScene(point).x);
    expect(local.gameToScene(point).y, oldMap.gameToScene(point).y);
  });

  test('a late artwork handoff cannot restore a previous selection', () async {
    final blocked = Completer<void>();
    final entered = Completer<void>();
    final controller = _controller(
      artwork: (path) async {
        if (path.startsWith('local-map-art/')) {
          if (!entered.isCompleted) entered.complete();
          await blocked.future;
        }
        return _picture();
      },
    );
    addTearDown(controller.dispose);
    addTearDown(() {
      if (!blocked.isCompleted) blocked.complete();
    });
    controller.updateViewport(const Size(320, 320));
    await controller.initialize(selectedMapId: 'interchange');
    final local = PreparedMap.fromJson(
      jsonDecode(jsonEncode(_map('interchange'))) as Map<String, dynamic>,
      assetRoot: 'local-map-art/interchange/new/',
    );
    final changing = controller.replaceArtwork(local);
    await Future.any([
      entered.future,
      changing.then<void>(
        (_) => fail('Replacement finished before requesting its artwork'),
      ),
    ]);
    await controller.selectPersistedMap('icebreaker');
    blocked.complete();
    expect(await changing, isTrue);
    // Let the already released read drain before asserting its scene stayed stale.
    await Future<void>(() {});
    expect(controller.preparedMap!.id, 'icebreaker');
    expect(controller.scene!.map.id, 'icebreaker');
    expect(controller.pack!.byId['interchange'], same(local));
  });

  group('place labels', () {
    final labels = [
      _label('Hall', 8, 8, ['Base']),
      _label('Roof', 24, 8, ['Upper']),
    ];

    Future<MapController> open({String map = 'interchange'}) async {
      final controller = _controller(labels: labels);
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: map);
      await _settled(controller);
      return controller;
    }

    List<String> texts(MapController c) => [
      for (final l in c.visiblePlaceLabels()) l.label.text,
    ];

    test(
      'place labels: base label stays visible under a selected overlay',
      () async {
        final controller = await open();
        controller.toggleFloor('Upper');
        expect(texts(controller), ['Hall', 'Roof']);
        expect(controller.selectedOverlayFloorIds, {'Upper'});
      },
    );

    test(
      'place labels: overlay label shows only while its overlay is selected',
      () async {
        final controller = await open();
        expect(texts(controller), ['Hall']);
        controller.toggleFloor('Upper');
        expect(texts(controller), contains('Roof'));
        controller.toggleFloor('Upper');
        expect(texts(controller), ['Hall']);
      },
    );

    test(
      'place labels: exclusive floor hides labels of other floors',
      () async {
        final controller = await open(map: 'icebreaker');
        expect(texts(controller), ['Hall']);
        controller.toggleFloor('Upper');
        expect(texts(controller), ['Roof']);
      },
    );

    test('place labels: map with an empty label list yields none', () async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      await _settled(controller);
      expect(controller.visiblePlaceLabels(), isEmpty);
    });

    test('place labels: project to screen coordinates of the view', () async {
      final controller = await open();
      final label = controller.visiblePlaceLabels().single;
      final expected = controller.transform.sceneToViewport(
        controller.preparedMap!.gameToScene(label.label.position),
      );
      expect(label.viewportPoint.x, closeTo(expected.x, 1e-9));
      expect(label.viewportPoint.y, closeTo(expected.y, 1e-9));
    });

    test('place labels: marker updates keep the label projection', () async {
      final controller = await open();
      final before = controller.visiblePlaceLabels();
      controller.publishMarkers(null, changed: false);
      controller.setSearch('x');
      controller.setQuestFilters(name: 'q');
      controller.setSelectedMarker(null);
      controller.setRaidHighlights({'a'});
      expect(identical(controller.visiblePlaceLabels(), before), isTrue);
      controller.panBy(5, 0);
      expect(identical(controller.visiblePlaceLabels(), before), isFalse);
    });
  });

  group('outline hits follow outline visibility', () {
    late MapController controller;
    late ViewportPoint insideExtract;
    late ViewportPoint insideHazard;

    setUp(() async {
      controller = _controller(
        markers: [
          _marker(
            'gate',
            'extracts',
            4,
            4,
            name: 'Gate',
            details: {'faction': 'pmc'},
            outline: _square(2, 14),
          ),
          _marker(
            'minefield',
            'hazards',
            28,
            28,
            name: 'Minefield',
            outline: _square(18, 30),
          ),
        ],
      );
      addTearDown(controller.dispose);
      controller.updateViewport(const Size(320, 320));
      await controller.initialize(selectedMapId: 'interchange');
      insideExtract = controller.transform.sceneToViewport(ScenePoint(12, 20));
      insideHazard = controller.transform.sceneToViewport(ScenePoint(20, 12));
    });

    test('a hidden extract outline is not hit', () {
      expect(controller.hitTestMarker(insideExtract, radius: 1), isNull);
      expect(
        controller
            .hitTestMarker(insideExtract, radius: 1, hoveredMarkerId: 'gate')!
            .marker
            .id,
        'gate',
      );
      controller.setSelectedMarker('gate');
      expect(
        controller.hitTestMarker(insideExtract, radius: 1)!.marker.id,
        'gate',
      );
    });

    test(
      'a hovered extract keeps its hit over an overlapping hazard',
      () async {
        final overlap = _controller(
          markers: [
            _marker(
              'gate',
              'extracts',
              4,
              4,
              name: 'Gate',
              details: {'faction': 'pmc'},
              outline: _square(2, 14),
            ),
            _marker(
              'minefield',
              'hazards',
              18,
              18,
              name: 'Minefield',
              outline: _square(8, 20),
            ),
          ],
        );
        addTearDown(overlap.dispose);
        overlap.updateViewport(const Size(320, 320));
        await overlap.initialize(selectedMapId: 'interchange');
        final both = overlap.transform.sceneToViewport(ScenePoint(11, 21));

        // Hover and click both pass the hovered id, so a click inside the
        // highlighted extract selects the extract, not the zone on top.
        expect(
          overlap
              .hitTestMarker(both, radius: 1, hoveredMarkerId: 'gate')!
              .marker
              .id,
          'gate',
        );
        expect(
          overlap.hitTestMarker(both, radius: 1)!.marker.id,
          'minefield',
          reason: 'nothing hovered: the topmost drawn outline',
        );
      },
    );

    test('a hazard outline is still hit', () {
      expect(
        controller.hitTestMarker(insideHazard, radius: 1)!.marker.id,
        'minefield',
      );
    });
  });
}

Map<String, List<PreparedMarker>> _published(
  MapController controller,
  Map<String, List<Map<String, Object?>>> inventory,
) => {
  for (final map in controller.maps)
    map.id: switch (inventory[map.id]) {
      final markers? => [
        for (final marker in markers)
          PreparedMarker.fromJson(Map<String, dynamic>.from(marker)),
      ],
      null => map.markers,
    },
};

Map<String, Object?> _snapshotMarker({
  required String id,
  required String category,
  required String filterKey,
  required String name,
  required double x,
  required double z,
  Map<String, Object?> details = const {},
}) => {
  'id': id,
  'category': category,
  'filterKey': filterKey,
  'name': name,
  'position': {'x': x, 'z': z},
  'details': details,
  'source': {'mapId': 'interchange'},
  'outline': const [],
};

List<Map<String, dynamic>> _square(double from, double to) => [
  {'x': from, 'z': from, 'height': null},
  {'x': to, 'z': from, 'height': null},
  {'x': to, 'z': to, 'height': null},
  {'x': from, 'z': to, 'height': null},
];

class _RetryPackLoader extends PreparedMapPackLoader {
  _RetryPackLoader(Future<ByteData> Function(String) loadBytes, this.failure)
    : super(loadBytes: loadBytes);

  final Object failure;
  bool fail = true;

  @override
  Future<PreparedMapPack> load() {
    if (fail) return Future.error(failure);
    return super.load();
  }
}

MapController _controllerFor(Future<ByteData> Function(String) loadBytes) {
  final loader = PreparedMapPackLoader(loadBytes: loadBytes);
  return MapController(
    loader: loader,
    resources: NativeMapResourceOwner(loader),
  );
}

MapController _controller({
  Future<ByteData> Function(String)? artwork,
  List<Map<String, dynamic>>? markers,
  List<Map<String, dynamic>> labels = const [],
  int rotation = 0,
}) {
  final loader = PreparedMapPackLoader(
    loadBytes: preparedPackBytes(
      preparedPackManifest(
        maps: [
          _map(
            'interchange',
            markers: markers,
            labels: labels,
            rotation: rotation,
          ),
          _map('icebreaker', exclusive: true, labels: labels),
        ],
      ),
      other: (path) async => artwork == null ? _picture() : artwork(path),
    ),
    loadLocalBytes: artwork,
  );
  return MapController(
    loader: loader,
    resources: NativeMapResourceOwner(loader),
  );
}

Map<String, dynamic> _map(
  String id, {
  bool exclusive = false,
  List<Map<String, dynamic>>? markers,
  List<Map<String, dynamic>> labels = const [],
  int rotation = 0,
}) => {
  'id': id,
  'name': '$id fixture',
  'kind': 'vector',
  'geometry': {
    'rotation': rotation,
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
  'layerOrder': ['Base', 'Upper'],
  'floors': [
    {
      'id': 'Base',
      'base': true,
      'manual': true,
      'exclusive': exclusive,
      'attachedIds': [],
      'extents': [],
      'artwork': {
        'components': [
          {
            'id': 'Base',
            'type': 'vector',
            'path': '$id-base.vec',
            'effects': [],
          },
        ],
      },
    },
    {
      'id': 'Upper',
      'base': false,
      'manual': true,
      'exclusive': exclusive,
      'attachedIds': [],
      'extents': [
        if (exclusive)
          {
            'height': [3, 5],
            'bounds': [],
          },
      ],
      'artwork': {
        'components': [
          {
            'id': 'Upper',
            'type': 'vector',
            'path': '$id-upper.vec',
            'effects': [],
          },
        ],
      },
    },
  ],
  'markers':
      markers ??
      [
        {
          'id': 'unknown',
          'category': 'switches',
          'name': 'Unknown height',
          'position': {'x': 8, 'z': 24, 'height': null},
          'details': {},
          'source': {'url': 'fixture'},
        },
        {
          'id': 'upper',
          'category': 'switches',
          'name': 'Explicit upper',
          'floorId': 'Upper',
          'position': {'x': 24, 'z': 8, 'height': 0},
          'details': {},
          'source': {'url': 'fixture'},
        },
      ],
  'labels': labels,
  'attribution': {'author': 'Independent fixture'},
};
Map<String, dynamic> _marker(
  String id,
  String category,
  double x,
  double z, {
  String? name,
  String? filterKey,
  Map<String, dynamic> details = const {},
  List<Map<String, dynamic>> outline = const [],
}) => {
  'id': id,
  'category': category,
  'name': name ?? id,
  'filterKey': ?filterKey,
  'position': {'x': x, 'z': z, 'height': null},
  'details': {...details, if (outline.isNotEmpty) 'outline': outline},
  'outline': outline,
  'source': {'url': 'fixture'},
};

Map<String, dynamic> _label(
  String text,
  double x,
  double z,
  List<String> floorIds,
) => {
  'text': text,
  'position': {'x': x, 'z': z},
  'rotation': 0,
  'size': 80,
  'floorIds': floorIds,
};

ByteData _picture() => ByteData.sublistView(
  compiler.encodeSvg(
    xml: '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><rect width="32" height="32" fill="#336699"/></svg>',
    debugName: 'independent-controller-fixture',
    enableClippingOptimizer: false,
    enableMaskingOptimizer: false,
    enableOverdrawOptimizer: false,
  ),
);
Future<void> _settled(MapController controller) async {
  if (!controller.loading) return;
  final completer = Completer<void>();
  void listener() {
    if (!controller.loading && !completer.isCompleted) completer.complete();
  }

  controller.addListener(listener);
  try {
    await completer.future.timeout(const Duration(seconds: 5));
  } finally {
    controller.removeListener(listener);
  }
}
