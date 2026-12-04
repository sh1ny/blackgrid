import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as image;
import 'package:test/test.dart' show Timeout;

import 'package:targrid/maps/artwork_geometry.dart';

import '../../tool/maps/calibration.dart';
import '../../tool/maps/pack.dart';
import '../../tool/maps/place_labels.dart';

import 'package:targrid/maps/live_map_normalizer.dart'
    show canonicalJson, prepareMarkers;

/// The timeout for a `qualification` test that runs a full artwork staging or
/// [rebuildCandidate].
///
/// A full rebuild of every map took about 2 minutes on GitHub runners, so these
/// tests timed out at the 2-minute `qualification` tag default in CI runs
/// 42395244727, 42410087351 and 42410085044. Pass this as the `timeout`
/// of each such test or group, and of the first test of a suite whose
/// `setUpAll` builds the fixtures, because that time counts against it.
const fullRebuildTimeout = Timeout(Duration(minutes: 10));

/// A fixed toolchain record for fixture builds, never read from the lock.
const fixtureToolchain = <String, String>{
  'xml': '6.6.1',
  'image': '4.12.0',
  'vector_graphics_compiler': '1.3.0',
  'vector_graphics': '1.2.5',
  'vector_graphics_codec': '1.1.13',
};

// Owned by one qualification suite, never by a process-global cache. Only
// private copies are returned to mutation tests; the two complete builds and
// reduced template remain read-only after construction.
class MapPreparationFixtures {
  MapPreparationFixtures._(this.root);
  final Directory root;
  Directory get raw => Directory('${root.path}/raw');
  Directory get first => Directory('${root.path}/first');
  Directory get second => Directory('${root.path}/second');
  Directory get _small => Directory('${root.path}/small');

  static Future<MapPreparationFixtures> create(Directory root) async {
    final fixtures = MapPreparationFixtures._(root);
    final context = MapBuildContext.reviewedConfiguration();
    await materializeFullRaw(fixtures.raw);
    await rebuildCandidate(
      await FrozenInputs.open(fixtures.raw),
      fixtures.first,
      context: context,
      toolchain: fixtureToolchain,
    );
    await rebuildCandidate(
      await FrozenInputs.open(fixtures.raw),
      fixtures.second,
      context: context,
      toolchain: fixtureToolchain,
    );
    await fixtures._makeSmallTemplate();
    return fixtures;
  }

  Future<Directory> copyCandidate(Directory destination) async {
    await copyPack(_small, destination);
    return destination;
  }

  Future<void> _makeSmallTemplate() async {
    final manifest = await readManifest(first);
    final calibration = jsonDecode(
      await packFile(first, 'evidence/calibration.json').readAsString(),
    ) as Map<String, dynamic>;
    final metadata = jsonDecode(
      await packFile(first, 'evidence/metadata/maps.json').readAsString(),
    ) as List;
    final index = jsonDecode(
      await packFile(first, 'evidence/sources.json').readAsString(),
    ) as Map<String, dynamic>;
    final selected = <String, Set<String>>{
      for (final local in calibration['maps'] as List)
        local['id'] as String: {
          if (local['kind'] == 'vector')
            for (final floor in local['floors'] as List) floor['id'] as String
          else if (local['id'] == 'icebreaker')
            'Helipad'
          else
            (local['floors'] as List).singleWhere(
                  (floor) => floor['base'] == true,
                )['id']
                as String,
        },
    };
    for (final local in calibration['maps'] as List) {
      final ids = selected[local['id']]!;
      (local['floors'] as List).removeWhere(
        (floor) => !ids.contains(floor['id']),
      );
      final assignments = local['markerFloorAssignments'] as Map?;
      assignments?.removeWhere(
        (_, assignment) => !ids.contains(assignment['floorId']),
      );
      final upstream = interactiveMetadata(
        metadata,
        local['sourceKey'] as String,
      );
      if (local['kind'] == 'raster') {
        // This deliberately smaller historical calibration retains one whole
        // floor family, with one base, rather than shortening any tile grid.
        (local['floors'] as List).single['base'] = true;
        upstream['tilePath'] =
            (local['floors'] as List).single['sourceTileUrl'];
        upstream['layers'] = <Object>[];
      }
    }
    final snapshot = jsonDecode(
      await packFile(first, 'evidence/markers/maps.json').readAsString(),
    ) as Map<String, dynamic>;
    final translations =
        (jsonDecode(
              await packFile(
                first,
                'evidence/markers/maps_en.json',
              ).readAsString(),
            ) as Map<String, dynamic>)['data']
            as Map<String, dynamic>;
    final keptTilePaths = <String>{};
    final keptOutputPaths = <String>{};
    void keepTiles(Map artwork) {
      for (final tile in artwork['tiles'] as List) {
        keptTilePaths.add(tile['sourcePath'] as String);
        keptOutputPaths.add(
          tile['empty'] == true
              ? 'evidence/tile-alpha/${tile['sourceSha256']}.png'
              : tile['path'] as String,
        );
      }
    }

    for (final map in manifest['maps'] as List) {
      final ids = selected[map['id']]!;
      (map['floors'] as List).removeWhere(
        (floor) => !ids.contains(floor['id']),
      );
      final local = (calibration['maps'] as List).singleWhere(
        (local) => local['id'] == map['id'],
      ) as Map<String, dynamic>;
      map['markers'] = prepareMarkers(snapshot, translations, local);
      if (local.containsKey('markerFloorAssignments')) {
        map['markerFloorAssignments'] = local['markerFloorAssignments'];
      }
      if (map['kind'] == 'vector') {
        for (final floor in map['floors'] as List) {
          if (floor['sourceTileUrl'] != null) {
            keepTiles(floor['artwork'] as Map);
            continue;
          }
          for (final component in floor['artwork']['components'] as List) {
            keptOutputPaths.addAll([
              component['sourceSvg'] as String,
              component['compilerSvg'] as String,
              component['path'] as String,
            ]);
          }
        }
      } else {
        (map['floors'] as List).single['base'] = true;
        for (final floor in map['floors'] as List) {
          keepTiles(floor['artwork'] as Map);
        }
      }
      for (final dependency in map['rasterDependencies'] as List? ?? []) {
        keepTiles(dependency['artwork'] as Map);
      }
      // The reduced floors can change the base floor, so the labels follow
      // validation: derived again from the reduced candidate's own metadata.
      map['labels'] = manifestLabels(
        interactiveMetadata(metadata, local['sourceKey'] as String),
        mapId: map['id'] as String,
        baseFloorId:
            (map['floors'] as List).cast<Map>().singleWhere(
                  (floor) => floor['base'] == true,
                )['id']
                as String,
      );
    }
    (index['sources'] as List).removeWhere(
      (entry) =>
          (entry['path'] as String).startsWith('tiles/') &&
          !keptTilePaths.contains(entry['path']),
    );
    keptOutputPaths.addAll([
      for (final output in manifest['outputs'] as List)
        if (!(output['path'] as String).startsWith('artwork/') &&
            !(output['path'] as String).startsWith('evidence/tile-alpha/'))
          output['path'] as String,
    ]);
    await _small.create();
    (manifest['outputs'] as List).removeWhere(
      (output) => !keptOutputPaths.contains(output['path']),
    );
    const rewrittenEvidence = {
      'evidence/calibration.json',
      'evidence/metadata/maps.json',
      'evidence/sources.json',
    };
    for (final path in keptOutputPaths.difference(rewrittenEvidence)) {
      final target = packFile(_small, path);
      await target.parent.create(recursive: true);
      await packFile(first, path).copy(target.path);
    }

    // A second visible Labs tile ensures forged-empty rejection is about its
    // decoded witness, not the unrelated last-visible-floor requirement.
    final labs = (manifest['maps'] as List).singleWhere(
      (map) => map['id'] == 'thelab',
    );
    final tiles = labs['floors'][0]['artwork']['tiles'] as List;
    final solid = tiles.singleWhere((tile) => tile['x'] == 0 && tile['y'] == 0);
    final extra = tiles.singleWhere((tile) => tile['x'] == 1 && tile['y'] == 0);
    extra['empty'] = false;
    extra['sourceSha256'] = solid['sourceSha256'];
    extra['alphaBounds'] = List<dynamic>.from(solid['alphaBounds'] as List);
    extra['path'] = 'artwork/thelab/First_Level/1/0.png';
    final extraFile = packFile(_small, extra['path'] as String);
    await extraFile.parent.create(recursive: true);
    await packFile(_small, solid['path'] as String).copy(extraFile.path);
    (manifest['outputs'] as List).add({
      'path': extra['path'],
      'sha256': solid['sourceSha256'],
    });
    final extraSource = (index['sources'] as List).singleWhere(
      (source) => source['path'] == extra['sourcePath'],
    );
    extraSource['sha256'] = solid['sourceSha256'];
    labs['displayCrop']['right'] = 176;

    await Directory('${_small.path}/evidence/metadata').create(recursive: true);
    await packFile(
      _small,
      'evidence/calibration.json',
    ).writeAsString(canonicalJson(calibration));
    await packFile(
      _small,
      'evidence/metadata/maps.json',
    ).writeAsString(canonicalJson(metadata));
    for (final path in ['calibration.json', 'metadata/maps.json']) {
      final entry = (index['sources'] as List).singleWhere(
        (source) => source['path'] == path,
      );
      entry['sha256'] = sha256
          .convert(await packFile(_small, 'evidence/$path').readAsBytes())
          .toString();
    }
    final indexBytes = utf8.encode(canonicalJson(index));
    await packFile(_small, 'evidence/sources.json').writeAsBytes(indexBytes);
    manifest['sourceGeneration'] = sha256.convert(indexBytes).toString();
    await saveManifest(_small, manifest, refreshOutputs: true);
    // Published validation binds the pack to its own frozen historical floors;
    // no current-calibration rebuild bypass is introduced.
    await validateCandidate(_small);
  }
}

// Manifest-shaped authored metadata with explicitly synthetic artwork paths.
// For parser/geometry/floor tests only, never a placement or source-closure
// oracle. The preparation fixtures above separately materialize complete grids.
Map<String, dynamic> preparedMapMetadataFixture(String sourceKey) {
  final raw =
      jsonDecode(jsonEncode(calibrationFor(sourceKey))) as Map<String, dynamic>;
  final frame = raw['artworkFrame'] as Map;
  raw['displayCrop'] = {
    'left': 0,
    'top': 0,
    'right': frame['width'],
    'bottom': frame['height'],
  };
  final order = <String>[];
  for (final floor in raw['floors'] as List) {
    floor['extents'] = <Object>[];
    if (raw['kind'] == 'vector' && floor['sourceTileUrl'] == null) {
      final ids =
          (floor['componentIds'] as List?) ??
          [floor['id'], ...(floor['attachedIds'] as List)];
      order.addAll(ids.cast<String>());
      floor['artwork'] = {
        'components': [
          for (final id in ids)
            {
              'id': id,
              'type': 'vector',
              'path': 'artwork/${raw['id']}/$id.vec',
              'effects': <Object>[],
            },
        ],
      };
    } else {
      floor['artwork'] = {
        'tiles': [
          {
            'x': 0,
            'y': 0,
            'empty': false,
            'path': 'artwork/${raw['id']}/${floor['id']}/0/0.png',
          },
        ],
      };
    }
  }
  if (raw['kind'] == 'vector') raw['layerOrder'] = order;
  for (final dependency in (raw['rasterDependencies'] as List? ?? [])) {
    dependency['artwork'] = {
      'tiles': [
        for (var x = 0; x < 16; x++)
          for (var y = 0; y < 16; y++)
            {
              'x': x,
              'y': y,
              'empty': false,
              'path':
                  'artwork/dependencies/${raw['id']}/${dependency['id']}/$x/$y.png',
            },
      ],
    };
  }
  raw['markers'] = <Object>[];
  raw['labels'] = <Object>[];
  raw['attribution'] = {'author': 'Synthetic structural fixture'};
  return raw;
}

Future<Map<String, dynamic>> readManifest(Directory candidate) async =>
    jsonDecode(await packFile(candidate, 'manifest.json').readAsString())
        as Map<String, dynamic>;

Uint8List png(int width, int height, {bool empty = false}) {
  final picture = image.Image(width: width, height: height, numChannels: 4);
  if (!empty) picture.setPixelRgba(0, 0, 20, 40, 60, 255);
  return image.encodePng(picture);
}

Map<String, Object?> _fixtureBoss({
  required String mob,
  required num spawnChance,
  required String location,
  required num x,
  required num? y,
  required num z,
  num locationChance = .5,
}) => {
  'mob': mob,
  'spawnChance': spawnChance,
  'spawnLocations': [
    {
      'name': location,
      'spawnChance': locationChance,
      'positions': [
        {'x': x, 'y': y, 'z': z},
      ],
    },
  ],
};

/// Gives a synthetic interactive entry the heights the place label band table
/// is reviewed against, so [rebuildCandidate] can check the table.
///
/// The entry's top node is the first floor and layer `i` is floor `i + 1`, as
/// the synthetic metadata above is laid out. Floors the table leaves out get
/// no height.
void _giveFloorBandHeights(
  Map<String, Object?> interactive,
  String mapId,
  List<Map<String, Object?>> floors,
) {
  for (final band in placeLabelBandTable[mapId] ?? const <LabelFloorBand>[]) {
    final height = [band.min, band.max];
    switch (band.source) {
      case MapHeightRange():
        interactive['heightRange'] = height;
      case InterchangeHeightRange():
        interactive['_heightRange'] = height;
      case LayerExtent(:final name, :final extentIndex):
        final floor = floors.singleWhere(
          (floor) => floor['id'] == band.floorId,
        );
        final layer = (interactive['layers'] as List).singleWhere(
          (layer) =>
              layer['svgLayer'] == floor['id'] ||
              (floor['sourceTileUrl'] != null &&
                  layer['tilePath'] == floor['sourceTileUrl']),
        ) as Map;
        layer['name'] = name;
        final extents = (layer['extents'] ??= <Object>[]) as List;
        while (extents.length <= extentIndex) {
          extents.add(<String, Object?>{});
        }
        extents[extentIndex] = {'height': height};
    }
  }
}

/// Materializes the complete synthetic source closure for the calibration.
///
/// Omitting [calibration] uses the full reviewed fixture inventory.
Future<Directory> materializeFullRaw(
  Directory raw, {
  Map<String, dynamic>? calibration,
}) async {
  await raw.create();
  final sources = <Map<String, Object?>>[];
  final createdParents = <String>{};
  Future<void> put(String path, List<int> bytes) async {
    final file = File('${raw.path}/$path');
    final parent = file.parent;
    if (!createdParents.contains(parent.path)) {
      await parent.create(recursive: true);
      createdParents.add(parent.path);
    }
    await file.writeAsBytes(bytes);
    sources.add({
      'path': path,
      'url': 'https://example.invalid/$path',
      'sha256': sha256.convert(bytes).toString(),
    });
  }

  final frozenCalibration =
      calibration ??
      {
        'schemaVersion': 1,
        'maps': [
          for (final key in supportedMapSources.values) calibrationFor(key),
        ],
      };
  final locals = (frozenCalibration['maps'] as List)
      .cast<Map<String, Object?>>();
  await put('calibration.json', utf8.encode(canonicalJson(frozenCalibration)));
  final metadata = [];
  final mapData = <String, Object?>{};
  final solid = png(256, 256), empty = png(256, 256, empty: true);
  for (final local in locals) {
    final floors = (local['floors'] as List).cast<Map<String, Object?>>();
    final base = floors.singleWhere((floor) => floor['base'] == true);
    final geometry = local['geometry'] as Map;
    final calibrationEvidence =
        local['calibrationEvidence'] as Map? ?? const {};
    final dependencyPaths = <String, String>{
      for (final dependency in local['rasterDependencies'] as List? ?? [])
        dependency['id'] as String: dependency['sourceTileUrl'] as String,
    };
    final entry = <String, Object?>{
      'normalizedName': local['sourceKey'],
      'maps': [
        <String, Object?>{
          'key': local['sourceKey'],
          'projection': 'interactive',
          'author': 'Synthetic fixture author',
          'authorLink': 'https://example.invalid/',
          'transform':
              calibrationEvidence['sourceAffine'] ?? geometry['affine'],
          'coordinateRotation': geometry['rotation'],
          'bounds': geometry['bounds'],
          if (geometry['legacyPinBounds'] != null)
            'svgBounds': geometry['legacyPinBounds'],
          if (local['kind'] == 'vector') ...{
            'svgLayer': base['id'],
            if (dependencyPaths.containsKey(base['id']))
              'tilePath': dependencyPaths[base['id']],
          } else
            'tilePath': base['sourceTileUrl'],
          'layers': [
            for (final floor in floors.where((floor) => floor != base))
              <String, Object?>{
                if (local['kind'] == 'vector' &&
                    floor['sourceTileUrl'] == null) ...{
                  'svgLayer': floor['id'],
                  if (dependencyPaths.containsKey(floor['id']))
                    'tilePath': dependencyPaths[floor['id']],
                } else
                  'tilePath': floor['sourceTileUrl'],
              },
          ],
        },
      ],
    };
    _giveFloorBandHeights(
      (entry['maps'] as List).single as Map<String, Object?>,
      local['id'] as String,
      floors,
    );
    metadata.add(entry);
    mapData[local['id'] as String] = {
      'id': local['id'],
      'normalizedName': local['sourceKey'],
      if (local['id'] == 'interchange')
        'switches': [
          {
            'id': '6b9023f26446d73433823e872e6d69688083beaf',
            'name': 'Non-Kiba Alarms Switch',
            'position': {'x': -46.555, 'y': 37.347, 'z': -55.202},
            'bottom': 37.187,
            'top': 37.507,
            'outline': [
              {'x': -46.81, 'y': 37.347, 'z': -55.517},
              {'x': -46.3, 'y': 37.347, 'z': -55.517},
              {'x': -46.3, 'y': 37.347, 'z': -54.887},
              {'x': -46.81, 'y': 37.347, 'z': -54.887},
            ],
          },
        ],
      if (local['id'] == 'icebreaker')
        'extracts': [
          {
            'id': '9bf65c4c24d0153f1542a90ddabadb37198ab9ff',
            'name': 'Heli',
            'position': {'x': .28, 'y': 22.56, 'z': -66.03},
          },
        ],
      'spawns': [
        {
          'position': {'x': 2, 'y': null, 'z': 3},
          'zoneName': 'Independently authored offline fixture',
        },
      ],
      'bosses': switch (local['id']) {
        'customs' => [
          _fixtureBoss(
            mob: 'fixture-alpha',
            spawnChance: .37,
            location: 'Customs stronghold',
            locationChance: .81,
            x: 11.25,
            y: null,
            z: -4.5,
          ),
          _fixtureBoss(
            mob: 'fixture-alpha',
            spawnChance: .23,
            location: 'Customs stronghold',
            locationChance: .67,
            x: 11.25,
            y: null,
            z: -4.5,
          ),
          {
            'mob': 'fixture-empty-location',
            'spawnChance': .5,
            'spawnLocations': <Object>[],
          },
          {
            'mob': 'fixture-empty-position',
            'spawnChance': .5,
            'spawnLocations': [
              {
                'name': 'Empty position list',
                'spawnChance': .5,
                'positions': <Object>[],
              },
            ],
          },
        ],
        'reserve' => [
          _fixtureBoss(
            mob: 'fixture-beta',
            spawnChance: .62,
            location: 'Reserve bunker',
            locationChance: .19,
            x: -8.5,
            y: 2.25,
            z: 17.75,
          ),
        ],
        _ => <Object>[],
      },
    };
    for (final family in [
      for (final floor in floors)
        if (local['kind'] == 'raster' || floor['sourceTileUrl'] != null) floor,
      for (final dependency in local['rasterDependencies'] as List? ?? [])
        {'id': 'dependency-${dependency['id']}'},
    ]) {
      for (var x = 0; x < 16; x++) {
        for (var y = 0; y < 16; y++) {
          await put(
            rawTilePath(local['id'] as String, family['id'] as String, x, y),
            y == 0 && x == 0 ? solid : empty,
          );
        }
      }
    }
    if (local['kind'] == 'vector' && local['id'] != 'interchange') {
      final frame = local['artworkFrame'] as Map;
      final ids = <String>{
        for (final floor in floors)
          if (floor['sourceTileUrl'] == null) ...[
            floor['id'] as String,
            ...(floor['componentIds'] as List? ?? [floor['id']]).cast<String>(),
            ...(floor['attachedIds'] as List).cast<String>(),
          ],
      };
      final attachedOwners = <String, String>{
        for (final floor in floors)
          for (final id in (floor['attachedIds'] as List).cast<String>())
            id: floor['id'] as String,
      };
      // These groups are independently authored test marks, not invented
      // production geometry. Only the authored source frame and identities
      // are shared with calibration.
      final synthetic =
          '<svg xmlns="http://www.w3.org/2000/svg" '
          'viewBox="${(frame['viewBox'] as List).join(' ')}">'
          '${[for (final id in ids) '<g id="$id"'
                '${attachedOwners.containsKey(id) ? ' data-keep-with-group="${attachedOwners[id]}"' : ''}'
                '><path d="M0 0L1 0L1 1Z"/></g>'].join()}'
          '</svg>';
      await put(local['sourceSvgPath'] as String, utf8.encode(synthetic));
    }
  }
  await put('metadata/maps.json', utf8.encode(jsonEncode(metadata)));
  await put(
    'markers/maps.json',
    utf8.encode(
      jsonEncode({
        'data': {
          'maps': mapData,
          'mobs': {
            'fixture-alpha': {'name': 'FIXTURE_ALPHA'},
            'fixture-beta': {'name': 'FIXTURE_BETA'},
            'fixture-empty-location': {'name': 'FIXTURE_EMPTY_LOCATION'},
            'fixture-empty-position': {'name': 'FIXTURE_EMPTY_POSITION'},
          },
        },
      }),
    ),
  );
  await put(
    'markers/maps_en.json',
    utf8.encode(
      jsonEncode({
        'data': {
          'FIXTURE_ALPHA': 'Translated Alpha',
          'FIXTURE_BETA': 'Translated Beta',
        },
      }),
    ),
  );
  await put(
    'quests/tasks.json',
    utf8.encode('{"data":{"tasks":{},"questItems":{}}}'),
  );
  await put('quests/tasks_en.json', utf8.encode('{"data":{}}'));
  await put('quests/traders.json', utf8.encode('{"data":{}}'));
  await put('quests/traders_en.json', utf8.encode('{"data":{}}'));
  const svg = '''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1127.6852 947.02582">
<style>.shadow {filter:drop-shadow(0 0 2px #000)} .paint {stroke:url(#ramp)}</style>
<defs><linearGradient id="base"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#000"/></linearGradient><linearGradient id="ramp" xlink:href="#base" x1="0" x2="1"/></defs>
<g id="Ground_Level"><path d="M0 0L1 0L1 1Z"/></g>
<g id="First_Floor" fill="#123456"><g id="Structure-1" class="shadow"><path d="M1 1L2 1L2 2Z"/></g><g id="Pavament-1"><path d="M2 2L3 2L3 3Z"/></g><g id="Floor-1"><path d="M3 3L4 3L4 4Z"/></g><g id="Ramps-1" class="paint"><path d="M4 4L5 5"/></g></g>
<g id="Second_Floor"><g id="Structure-2" class="shadow"><path d="M5 5L6 5L6 6Z"/></g><g id="Floor-2"><path d="M6 6L7 6L7 7Z"/></g><g id="Ramps-2" class="paint"><path d="M7 7L8 8"/></g></g>
</svg>''';
  await put('interchange/Interchange.svg', utf8.encode(svg));
  await put(
    'terms/svg-maps-README.md',
    utf8.encode('Independently authored test terms, not production artwork'),
  );
  await put(
    'terms/svg-maps-LICENSE.md',
    utf8.encode('Independently authored test terms'),
  );
  // The pack carries the place label source's licence text; validation
  // requires it.
  await put(
    'terms/tarkov-dev-software-LICENSE.txt',
    utf8.encode('Independently authored test terms'),
  );
  sources.sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));
  await File('${raw.path}/sources.json')
      .writeAsString(canonicalJson({'schemaVersion': 1, 'sources': sources}));
  return raw;
}

Future<void> saveManifest(
  Directory candidate,
  Map<String, dynamic> manifest, {
  bool refreshOutputs = false,
}) async {
  if (refreshOutputs) {
    for (final output in manifest['outputs'] as List) {
      output['sha256'] = sha256
          .convert(
            await packFile(candidate, output['path'] as String).readAsBytes(),
          )
          .toString();
    }
    (manifest['outputs'] as List).sort(
      (a, b) => (a['path'] as String).compareTo(b['path'] as String),
    );
  }
  await packFile(
    candidate,
    'manifest.json',
  ).writeAsString(canonicalJson(manifest));
}

Future<void> copyPack(Directory source, Directory destination) async {
  await destination.create(recursive: true);
  await for (final entity in source.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = entity.path
        .substring(source.path.length + 1)
        .replaceAll('\\', '/');
    final target = packFile(destination, relative);
    await target.parent.create(recursive: true);
    await entity.copy(target.path);
  }
}
