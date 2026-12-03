import 'artwork_layer_extents.dart';

/// The logical source index path of a tile at the given grid coordinate.
String rawTilePath(String mapId, String floorId, int x, int y) =>
    'tiles/$mapId/$floorId/$x/$y.png';

/// The default vector source for the legacy Interchange calibration.
const vectorSourcePath = 'interchange/Interchange.svg';

/// Finds the interactive metadata rendition for the given source key.
Map<String, dynamic> interactiveMetadata(
  List<dynamic> metadata,
  String sourceKey,
) {
  final map = metadata.cast<Map<String, dynamic>>().singleWhere(
    (m) => m['normalizedName'] == sourceKey,
  );
  return (map['maps'] as List).cast<Map<String, dynamic>>().singleWhere(
    (m) => m['key'] == sourceKey && m['projection'] == 'interactive',
  );
}

/// Reconciles calibrated floor families and attaches their frozen extents.
List<Map<String, Object?>> reconcileFloors(
  Map<String, Object?> local,
  Map<String, dynamic> upstream,
) {
  final floors = (local['floors'] as List).cast<Map<String, Object?>>();
  final mapId = local['id'];
  final layers = upstream['layers'] as List? ?? const [];
  final byFloor = <Object?, List<Map<String, Object?>>>{};
  final sourceLayers = <String>{};
  final isVector = local['kind'] == 'vector';
  void addRendition(Object? svg, Object? tile) {
    if (isVector && svg is String && svg.isNotEmpty) {
      sourceLayers.add(svg);
    } else if (tile is String && tile.isNotEmpty) {
      sourceLayers.add(tile);
    }
  }

  addRendition(upstream['svgLayer'], upstream['tilePath']);
  for (final (index, layer) in layers.indexed) {
    if (layer is! Map) {
      throw FormatException('$mapId: layer #$index must be an object');
    }
    final svg = layer['svgLayer'];
    final tile = layer['tilePath'];
    addRendition(svg, tile);
    final useSvg = svg is String && svg.isNotEmpty;
    final identity = useSvg ? svg : tile;
    final name = switch (layer['name']) {
      final String value when value.trim().isNotEmpty => value,
      _ when identity is String && identity.isNotEmpty => identity,
      _ => '#$index',
    };
    final context = '$mapId: layer "$name"';
    final extents = sourceLayerExtents(layer, context);
    if (extents.isEmpty) continue;

    Map<String, Object?>? owner;
    if (identity is String && identity.isNotEmpty) {
      final key = useSvg ? 'id' : 'sourceTileUrl';
      for (final floor in floors) {
        if (floor[key] != identity) continue;
        if (owner != null) {
          throw FormatException('$context: $identity matches multiple floors');
        }
        owner = floor;
      }
    }
    if (owner == null) {
      throw FormatException('$context: $identity matches no prepared floor');
    }
    final attached = byFloor[owner['id']] ??= [];
    for (final extent in extents) {
      attached.add(normalizeSourceExtent(extent, context));
    }
  }
  for (final floor in floors) {
    final identity = floor['sourceTileUrl'] ?? floor['id'];
    if (!sourceLayers.contains(identity)) {
      throw FormatException('Upstream silently lost required floor $identity');
    }
  }
  final rasterDependencies = (local['rasterDependencies'] as List? ?? [])
      .cast<Map>();
  if (rasterDependencies.isNotEmpty) {
    final declared = <String>{
      if (upstream['tilePath'] is String) upstream['tilePath'] as String,
      for (final layer in layers)
        if (layer['tilePath'] is String) layer['tilePath'] as String,
    };
    final required = rasterDependencies
        .map((resource) => resource['sourceTileUrl'] as String)
        .toSet();
    if (required.length != rasterDependencies.length ||
        declared.length != required.length ||
        !declared.containsAll(required)) {
      throw const FormatException(
        'Metadata raster dependency closure differs from calibration',
      );
    }
    for (final resource in rasterDependencies) {
      if (!floors.any((floor) => floor['id'] == resource['id'])) {
        throw const FormatException('Raster dependency has unknown floor');
      }
    }
  }
  final expected = floors.map((f) => f['sourceTileUrl'] ?? f['id']).toSet();
  if (!expected.containsAll(sourceLayers)) {
    throw FormatException(
      'Upstream added uncalibrated floors: ${sourceLayers.difference(expected)}',
    );
  }
  return [
    for (final floor in floors)
      {...floor, 'extents': byFloor[floor['id']] ?? const []},
  ];
}
