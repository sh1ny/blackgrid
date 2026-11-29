import 'package:blackgrid/domain/map_coordinates.dart';
import 'package:blackgrid/domain/map_floors.dart';
import 'package:blackgrid/maps/prepared_map.dart';
import 'package:test/test.dart';

import '../../tool/maps/calibration.dart' show supportedMapSources;
import '../support/map_preparation_fixtures.dart'
    show preparedMapMetadataFixture;

void main() {
  // Expected floor identities are source-observation data, not obtained from
  // policy.floors or projection output. These are policy/parity tests, not
  // independent game-to-artwork placement qualification.
  final conventionalFloors = <String, List<String>>{
    'factory': ['Basement', 'Ground_Floor', 'Second_Floor', 'Third_Floor'],
    'customs': [
      'Underground_Level',
      'Ground_Level',
      'Second_Floor',
      'Third_Floor',
      'Fourth_Floor',
    ],
    'woods': ['Ground_Level'],
    'shoreline': [
      'Underground_Level',
      'Ground_Level',
      'Second_Floor',
      'Third_Floor',
    ],
    'interchange': ['Ground_Level', 'First_Floor', 'Second_Floor'],
    'reserve': [
      'Bunkers',
      'Ground_Level',
      'Second_Floor',
      'Third_Floor',
      'Fourth_Floor',
      'Fifth_Floor',
    ],
    'lighthouse': ['Ground_Level'],
    'streetsoftarkov': [
      'Underground_Level',
      'Ground_Level',
      'Second_Floor',
      'Third_Floor',
      'Fourth_Floor',
      'Fifth_Floor',
    ],
    'groundzero': [
      'Underground_Level',
      'Ground_Level',
      'Second_Floor',
      'Third_Floor',
    ],
    'terminal': ['Ground_Level'],
    'labyrinth': ['Main_Level'],
  };
  const attachedBaseMaps = {
    'customs',
    'shoreline',
    'streetsoftarkov',
    'groundzero',
    'terminal',
  };
  for (final entry in conventionalFloors.entries) {
    test(
      '${entry.key} every authored floor composes manually with explicit ownership',
      () {
        final map = PreparedMap.fromJson(
          preparedMapMetadataFixture(supportedMapSources[entry.key]!),
          assetRoot: 'fixture/',
        );
        final policy = map.floorPolicy;
        final baseId = switch (entry.key) {
          'factory' => 'Ground_Floor',
          'labyrinth' => 'Main_Level',
          _ => 'Ground_Level',
        };
        final overlays = entry.value.where((id) => id != baseId).toList();
        final expectedBase = [
          baseId,
          if (attachedBaseMaps.contains(entry.key)) 'First_Floor',
        ];
        expect(policy.floors.map((floor) => floor.id), entry.value);
        expect(policy.reset().visibleLayerIds, expectedBase);
        expect(policy.exclusive, isFalse);
        expect(policy.supportsAutomaticHeight, isFalse);
        var selection = policy.reset();
        for (final id in overlays) {
          expect(
            selection.isVisible(
              floorId: id,
              unknownHeight: UnknownHeightVisibility.visible,
            ),
            isFalse,
          );
          selection = selection.toggle(id);
          expect(selection.visibleLayerIds, containsAll([...expectedBase, id]));
          expect(
            selection.isVisible(
              floorId: id,
              unknownHeight: UnknownHeightVisibility.hidden,
            ),
            isTrue,
          );
        }
        expect(selection.selectedOverlayIds, overlays.toSet());
        for (final id in overlays.reversed) {
          selection = selection.toggle(id);
          expect(selection.isLayerVisible(id), isFalse);
          expect(selection.visibleLayerIds, containsAll(expectedBase));
        }
        expect(selection.visibleLayerIds, expectedBase);
        final sample = GamePoint(0, 0, height: 1);
        expect(policy.floorForPosition(sample), isNull);
        final state = MapFloorState.initial(policy);
        expect(state.withPlayerPosition(sample), same(state));
        expect(
          selection.isVisible(unknownHeight: UnknownHeightVisibility.hidden),
          isFalse,
        );
        if (attachedBaseMaps.contains(entry.key)) {
          expect(
            () => selection.selectOnly('First_Floor'),
            throwsArgumentError,
          );
          expect(selection.isLayerVisible('First_Floor'), isTrue);
        }
        expect(() => selection.toggle('Unowned_Floor'), throwsArgumentError);
        expect(
          () => selection.selectedOverlayIds.clear(),
          throwsUnsupportedError,
        );
      },
    );
  }

  test('narrowest extent and stable floor id win in either order', () {
    final box = GameBounds(minX: 0, minZ: -4, maxX: 4, maxZ: 0);
    final shared = FloorExtent(HeightBand(0, 10), bounds: [box]);
    final narrow = FloorExtent(HeightBand(4, 7), bounds: [box]);
    final medium = FloorExtent(HeightBand(5, 9), bounds: [box]);
    final wide = MapFloor(
      id: 'Wide',
      label: 'Wide',
      extents: [FloorExtent(HeightBand(0, 20))],
    );
    for (final reverse in [false, true]) {
      final extents = [shared, narrow];
      final floors = [
        wide,
        MapFloor(
          id: 'Narrow_A',
          label: 'A',
          extents: reverse ? extents.reversed : extents,
        ),
        MapFloor(id: 'Narrow_B', label: 'B', extents: [medium, shared]),
      ];
      final policy = MapFloorPolicy(
        mapId: 'synthetic',
        baseId: 'Base',
        floors: [
          MapFloor(id: 'Base', label: 'Base'),
          ...(reverse ? floors.reversed : floors),
        ],
      );
      expect(policy.supportsAutomaticHeight, isTrue);
      // A beats B's higher minimum, even when A's wider span is visited first.
      expect(
        policy.floorForPosition(GamePoint(4, -4, height: 6))?.id,
        'Narrow_A',
      );
      // Below both narrow bands, the shared spans tie ahead of Wide.
      expect(
        policy.floorForPosition(GamePoint(4, -4, height: 0))?.id,
        'Narrow_A',
      );
      expect(policy.floorForPosition(GamePoint(4, -4, height: 10))?.id, 'Wide');
      expect(policy.floorForPosition(GamePoint(-1, -4, height: 6))?.id, 'Wide');
      expect(
        policy.floorForPosition(GamePoint(-1, -4, height: 20))?.id,
        'Base',
      );
      expect(policy.floorForPosition(GamePoint(0, 0)), isNull);
    }
  });

  test('exclusive selection resolves a known gap to base', () {
    final policy = MapFloorPolicy(
      mapId: 'synthetic',
      baseId: 'Base',
      exclusive: true,
      floors: [
        MapFloor(id: 'Base', label: 'Base'),
        MapFloor(
          id: 'Lower',
          label: 'Lower',
          extents: [
            FloorExtent(
              HeightBand(-10, -5),
              bounds: [GameBounds(minX: -8, minZ: -8, maxX: 8, maxZ: 8)],
            ),
          ],
        ),
      ],
    );
    final lower = MapFloorState.initial(policy)
        .withPlayerPosition(GamePoint(2, 0, height: -9));
    expect(lower.selection.visibleLayerIds, ['Lower']);
    final unresolved = lower.withPlayerPosition(GamePoint(2, 0));
    expect(unresolved.selection, same(lower.selection));
    expect(unresolved.playerFloor, isNull);
    expect(
      lower
          .withPlayerPosition(GamePoint(9, 0, height: -9))
          .selection
          .visibleLayerIds,
      ['Base'],
    );
    expect(
      lower
          .withPlayerPosition(GamePoint(2, 0, height: -5))
          .selection
          .visibleLayerIds,
      ['Base'],
    );
  });

  test('a manual no-op disables Auto without losing player floor evidence', () {
    final policy = MapFloorPolicy(
      mapId: 'synthetic',
      baseId: 'Base',
      floors: [
        MapFloor(id: 'Base', label: 'Base'),
        MapFloor(
          id: 'Upper',
          label: 'Upper',
          extents: [FloorExtent(HeightBand(3, 5))],
        ),
      ],
    );
    final following = MapFloorState.initial(policy)
        .withPlayerPosition(GamePoint(0, 0, height: 4));
    final manual = following.showOnly('Upper');
    expect(manual.autoFollowing, isFalse);
    expect(manual.selection, same(following.selection));
    expect(manual.playerFloor?.id, 'Upper');

    final sampledBase = manual.withPlayerPosition(GamePoint(0, 0, height: 0));
    expect(sampledBase.playerFloor?.id, 'Base');
    expect(sampledBase.selection.visibleLayerIds, ['Base', 'Upper']);
    expect(sampledBase.withAuto(true).selection.visibleLayerIds, ['Base']);
  });

  test('marker ownership prefers an explicit attached layer to position', () {
    final policy = MapFloorPolicy(
      mapId: 'synthetic',
      baseId: 'Base',
      exclusive: true,
      floors: [
        MapFloor(id: 'Base', label: 'Base', attachedLayerIds: ['Attached']),
        MapFloor(
          id: 'Upper',
          label: 'Upper',
          extents: [FloorExtent(HeightBand(3, 5))],
        ),
      ],
    );
    final high = GamePoint(0, 0, height: 4);
    final unknown = GamePoint(0, 0);
    expect(policy.floorIdForMarker(high, floorId: 'Attached'), 'Attached');
    expect(policy.floorIdForMarker(unknown, floorId: 'Attached'), 'Attached');
    expect(policy.floorIdForMarker(high), 'Upper');
    expect(policy.floorIdForMarker(GamePoint(0, 0, height: 0)), 'Base');
    expect(policy.floorIdForMarker(unknown), isNull);
  });

  test('selecting the additive base resets overlays', () {
    final map = PreparedMap.fromJson(
      preparedMapMetadataFixture('customs'),
      assetRoot: 'fixture/',
    );
    final policy = map.floorPolicy;
    final shown = policy.reset().toggle('Second_Floor').toggle('Third_Floor');
    expect(shown.selectOnly('Third_Floor').visibleLayerIds, [
      'Ground_Level',
      'First_Floor',
      'Third_Floor',
    ]);
    expect(shown.selectOnly(policy.base.id).visibleLayerIds, [
      'Ground_Level',
      'First_Floor',
    ]);
    expect(shown.toggle(policy.base.id).selectedOverlayIds, isEmpty);
  });

  test('invalid finite bands and structural floor identities reject', () {
    for (final value in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(() => HeightBand(value, 1), throwsArgumentError);
      expect(() => HeightBand(0, value), throwsArgumentError);
    }
    expect(() => HeightBand(1, 1), throwsArgumentError);
    expect(() => HeightBand(2, 1), throwsArgumentError);
    expect(() => FloorExtent(HeightBand(-1e308, 1e308)), throwsArgumentError);
    expect(
      () => MapFloorPolicy(
        mapId: 'thelab',
        baseId: 'base',
        floors: [
          MapFloor(id: 'base', label: 'Base', attachedLayerIds: ['attached']),
          MapFloor(id: 'attached', label: 'Invalid'),
        ],
      ),
      throwsArgumentError,
    );
  });
}
