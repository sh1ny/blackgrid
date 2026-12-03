import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart'
    as vector;

import 'artwork_geometry.dart';
import 'artwork_svg.dart';
import 'live_map_normalizer.dart' show canonicalJson;

/// The vector encoder used by the app and offline tools.
typedef VectorEncoder = Uint8List Function(String xml, String debugName);

/// A file representation and the original source identity for scene metadata.
typedef ArtworkInput = ({Uint8List bytes, String originalSha256});

/// The prepared scene record and the paths of its compiled vectors.
typedef PreparedArtwork = ({Map<String, Object?> record, List<String> vectors});

const _vectorMagic = [0x62, 0x2d, 0x88, 0x00];

/// Reads the prepared vector codec version, refusing a malformed header.
int vectorPayloadFormat(Uint8List bytes, String path) {
  if (bytes.length < 5) {
    throw FormatException('Vector payload $path is too short for a header');
  }
  for (var i = 0; i < _vectorMagic.length; i++) {
    if (bytes[i] != _vectorMagic[i]) {
      throw FormatException('Vector payload $path lacks the vector magic');
    }
  }
  return bytes[4];
}

/// Compiles normalized SVG using the prepared-pack encoder flags.
Uint8List encodeMapVector(String xml, String debugName) => vector.encodeSvg(
  xml: xml,
  debugName: debugName,
  warningsAsErrors: true,
  enableMaskingOptimizer: false,
  enableClippingOptimizer: false,
  enableOverdrawOptimizer: false,
);

/// Compiles one vector twice and refuses to publish a non-deterministic result.
Uint8List compileMapVector(
  String xml,
  String input,
  String output,
  VectorEncoder encode,
) {
  final bytes = encode(xml, input);
  final again = encode(xml, input);
  if (bytes.length != again.length ||
      Iterable<int>.generate(bytes.length).any((i) => bytes[i] != again[i])) {
    throw FormatException(
      'Vector compiler output is not deterministic: $output',
    );
  }
  return bytes;
}

/// The exclusive bounding rectangle of pixels with nonzero alpha.
class PngInspection {
  const PngInspection(this.empty, this.left, this.top, this.right, this.bottom);

  /// Whether this tile contributes no pixels to the prepared map.
  final bool empty;

  /// The minimum visible coordinates and maximum visible edge coordinates.
  final int left, top, right, bottom;
}

/// Checks that a tile is static and measures its visible alpha bounds.
PngInspection inspectPng(Uint8List bytes, {int expectedSize = 256}) {
  image.Image? decoded;
  try {
    decoded = image.decodePng(bytes);
  } catch (error) {
    throw FormatException('PNG decoding failed: $error');
  }
  if (decoded == null ||
      decoded.width != expectedSize ||
      decoded.height != expectedSize ||
      decoded.numFrames != 1) {
    throw FormatException(
      'PNG dimensions/frame mismatch; expected ${expectedSize}x$expectedSize',
    );
  }
  var left = expectedSize, top = expectedSize, right = 0, bottom = 0;
  for (final pixel in decoded) {
    if (pixel.a > 0) {
      left = math.min(left, pixel.x);
      top = math.min(top, pixel.y);
      right = math.max(right, pixel.x + 1);
      bottom = math.max(bottom, pixel.y + 1);
    }
  }
  return PngInspection(right == 0, left, top, right, bottom);
}

/// The evidence path of an omitted tile, keyed by its original source hash.
String emptyTileWitnessPath(String sourceHash) =>
    'evidence/tile-alpha/$sourceHash.png';

/// Whether a floor of a vector map is drawn solely with raster tiles.
bool isRasterOverlay(Map floor) => floor['sourceTileUrl'] != null;

/// Selects the floors represented in the source SVG.
List<Map<String, Object?>> svgFloors(List<Map<String, Object?>> floors) => [
  for (final floor in floors)
    if (!isRasterOverlay(floor)) floor,
];

/// The ordered component and attachment identifiers of an SVG floor.
List<String> floorComponents(Map<String, Object?> floor) => [
  ...(floor['componentIds'] as List? ?? [floor['id']]).cast<String>(),
  ...(floor['attachedIds'] as List).cast<String>(),
];

/// All selectable or attached layer identifiers used when normalizing SVGs.
Set<String> vectorSelectionIds(List<Map<String, Object?>> floors) => {
  for (final floor in floors) floor['id'] as String,
  for (final floor in floors) ...floorComponents(floor),
};

/// Refuses frozen metadata that would move the calibrated scene or saved pins.
void validateArtworkCalibration(
  Map<String, Object?> local,
  Map<String, dynamic> upstream,
) {
  final geometry = local['geometry'] as Map;
  final evidence = local['calibrationEvidence'] as Map?;
  String numbers(Object? value) {
    if (value is List) return '[${value.map(numbers).join(',')}]';
    if (value is! num || !value.isFinite) {
      throw const FormatException('Missing finite source calibration numbers');
    }
    return value.toDouble().toString();
  }

  final bounds = local['kind'] == 'vector'
      ? upstream['svgBounds'] ?? upstream['bounds']
      : upstream['bounds'];
  if (geometry['legacyPinBounds'] != null &&
      numbers(geometry['legacyPinBounds']) !=
          numbers(upstream['svgBounds'] ?? upstream['bounds'])) {
    throw FormatException(
      'Frozen original legacy pin basis changed for ${local['id']}',
    );
  }
  if (upstream['coordinateRotation'] != geometry['rotation'] ||
      numbers(upstream['transform']) !=
          numbers(evidence?['sourceAffine'] ?? geometry['affine']) ||
      numbers(bounds) != numbers(geometry['bounds'])) {
    throw FormatException(
      'Frozen metadata calibration changed for ${local['id']}',
    );
  }
}

/// Prepares maps into one caller-owned candidate directory or sink.
///
/// Reuses alpha facts and witnesses when multiple maps share a source. The
/// source reader admits only inputs the caller has verified. Put each instance
/// in a fresh isolate/scratch scope when preparing runtime artwork.
class MapArtworkPreparer {
  MapArtworkPreparer({required this.read, required this.write});

  /// Reads the verified representation of a logical artwork input.
  final Future<ArtworkInput> Function(String path) read;

  /// Writes an intermediate, compiled vector, raster tile, or witness.
  final Future<void> Function(String path, Uint8List bytes) write;

  final _decoded = <String, PngInspection>{};
  final _witnesses = <String>{};

  /// Builds the scene and artwork closure from a map's frozen calibration.
  ///
  /// The caller owns markers and labels; [svgSource] provides the original
  /// provenance for vector maps, not a network location to fetch here.
  Future<PreparedArtwork> prepare(
    Map<String, Object?> calibration,
    List<dynamic> metadata, {
    required Map<String, Object?>? svgSource,
    bool compileVectors = true,
    VectorEncoder encode = encodeMapVector,
  }) async {
    final local = Map<String, Object?>.of(calibration);
    final mapId = local['id'] as String;
    final sourceKey = local['sourceKey'] as String;
    final upstream = interactiveMetadata(metadata, sourceKey);
    validateArtworkCalibration(local, upstream);
    final floors = reconcileFloors(local, upstream);
    final vectors = <String>[];
    var crop = <num>[
      double.infinity,
      double.infinity,
      double.negativeInfinity,
      double.negativeInfinity,
    ];
    if (local['kind'] == 'vector') {
      final svgPath = local['sourceSvgPath'] as String? ?? vectorSourcePath;
      final source = utf8.decode((await read(svgPath)).bytes);
      if (canonicalJson(svgFrame(source)) !=
          canonicalJson(local['artworkFrame'])) {
        throw const FormatException(
          'Vector source frame differs from locked calibration',
        );
      }
      final svgLayers = svgFloors(floors);
      validateSvgFloorInventory(source, svgLayers);
      final allLayers = vectorSelectionIds(svgLayers);
      final sourceOrder = svgLayerOrder(source, {
        for (final floor in svgLayers) ...floorComponents(floor),
      });
      // Attached base content can interleave with selectable overlays.
      local['layerOrder'] = sourceOrder;
      for (final floor in floors) {
        if (isRasterOverlay(floor)) {
          final id = floor['id'] as String;
          floor['artwork'] = {
            'tiles': await _tiles(mapId, id, 'artwork/$mapId/$id'),
          };
          continue;
        }
        final components = <Map<String, Object?>>[];
        final ids = floorComponents(floor).toSet();
        for (final id in sourceOrder.where(ids.contains)) {
          final normal = normalizeSvgFloor(source, {id}, allLayers);
          final transferable = compilerSvg(normal, id);
          final path = 'artwork/$mapId/$id.svg';
          final compilerPath = 'artwork/$mapId/$id.compiler.svg';
          final vectorPath = 'artwork/$mapId/$id.vec';
          await write(path, utf8.encode(normal));
          await write(compilerPath, utf8.encode(transferable.xml));
          if (compileVectors) {
            await write(
              vectorPath,
              compileMapVector(
                transferable.xml,
                compilerPath,
                vectorPath,
                encode,
              ),
            );
            vectors.add(vectorPath);
          }
          components.add({
            'id': id,
            'sourceSvg': path,
            'compilerSvg': compilerPath,
            'path': vectorPath,
            'type': 'vector',
            'effects': transferable.effects,
          });
        }
        if (components.length != ids.length) {
          throw FormatException(
            'Missing ordered floor components for ${floor['id']}',
          );
        }
        floor['artwork'] = {'components': components};
      }
      final frame = local['artworkFrame'] as Map;
      crop = [0, 0, frame['width'] as num, frame['height'] as num];
    } else {
      final frame = local['artworkFrame'] as Map;
      final stride = frame['tileStride'] as num;
      final extent = frame['tileImageExtent'] as num;
      for (final floor in floors) {
        final id = floor['id'] as String;
        floor['artwork'] = {
          'tiles': await _tiles(
            mapId,
            id,
            'artwork/$mapId/$id',
            visible: (x, y, tile) {
              crop = [
                math.min(crop[0], x * stride + tile.left / 256 * extent),
                math.min(crop[1], y * stride + tile.top / 256 * extent),
                math.max(crop[2], x * stride + tile.right / 256 * extent),
                math.max(crop[3], y * stride + tile.bottom / 256 * extent),
              ];
            },
          ),
        };
      }
      crop = [crop[0].floor(), crop[1].floor(), crop[2].ceil(), crop[3].ceil()];
    }
    local['displayCrop'] = {
      'left': crop[0],
      'top': crop[1],
      'right': crop[2],
      'bottom': crop[3],
    };
    if (local['rasterDependencies'] case final List raw) {
      local['rasterDependencies'] = [
        for (final rawDependency in raw.cast<Map<String, Object?>>())
          {
            ...rawDependency,
            'artwork': {
              'tiles': await _tiles(
                mapId,
                'dependency-${rawDependency['id']}',
                'artwork/dependencies/$mapId/${rawDependency['id']}',
              ),
            },
          },
      ];
    }
    local['floors'] = floors;
    local['attribution'] = {
      'author': upstream['author'],
      'authorLink': upstream['authorLink'],
      'sourceKey': sourceKey,
      'termsStatus': local['kind'] == 'vector'
          ? 'CC-BY-NC-SA-4.0-with-published-README-restrictions'
          : 'published-credit-evidence-no-owner-clearance-asserted',
      if (local['kind'] == 'vector' && floors.any(isRasterOverlay))
        'rasterOverlayTermsStatus':
            'published-credit-evidence-no-owner-clearance-asserted',
      if (local['kind'] == 'vector')
        'artworkSource': {
          ...svgSource!,
          'termsPaths': [
            'terms/svg-maps-README.md',
            'terms/svg-maps-LICENSE.md',
          ],
        },
    };
    return (record: local, vectors: vectors);
  }

  Future<List<Map<String, Object?>>> _tiles(
    String map,
    String grid,
    String root, {
    void Function(int, int, PngInspection)? visible,
  }) async {
    final inventory = <Map<String, Object?>>[];
    var hasVisible = false;
    for (var x = 0; x < 16; x++) {
      for (var y = 0; y < 16; y++) {
        final path = rawTilePath(map, grid, x, y);
        final (:bytes, originalSha256: hash) = await read(path);
        final tile = _decoded.putIfAbsent(hash, () => inspectPng(bytes));
        final record = <String, Object?>{
          'x': x,
          'y': y,
          'empty': tile.empty,
          'sourcePath': path,
          'sourceSha256': hash,
        };
        if (tile.empty) {
          if (_witnesses.add(hash)) {
            await write(emptyTileWitnessPath(hash), bytes);
          }
        } else {
          hasVisible = true;
          final output = '$root/$x/$y.png';
          await write(output, bytes);
          record['path'] = output;
          record['alphaBounds'] = [
            tile.left,
            tile.top,
            tile.right,
            tile.bottom,
          ];
          visible?.call(x, y, tile);
        }
        inventory.add(record);
      }
    }
    if (!hasVisible) {
      throw FormatException('Required floor $grid has no decoded artwork');
    }
    return inventory;
  }
}
