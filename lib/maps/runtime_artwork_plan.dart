import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../domain/settings.dart' show supportedMaps;
import 'artwork_geometry.dart' show rawTilePath, vectorSourcePath;
import 'downloaded_map_pack.dart';
import 'prepared_map.dart';

/// The maximum decoded HTTP body for one artwork source.
const runtimeArtworkBodyLimit = 8 * 1024 * 1024;

/// The maximum decoded HTTP bytes in an install action.
const runtimeArtworkRunLimit = 128 * 1024 * 1024;

/// The maximum byte length of the release's map manifest.
const runtimeArtworkManifestLimit = 64 * 1024 * 1024;

/// The maximum byte length of a supporting control document.
const runtimeArtworkControlLimit = 16 * 1024 * 1024;

const _pathLimit = 16384;
const _pointerPath = 'assets/maps/active.json';
const _mapRoot = 'assets/maps/';
const _calibrationPath = 'calibration.json';
const _metadataPath = 'metadata/maps.json';
final _hashPattern = RegExp(r'^[a-f0-9]{64}$');
final _revisionPattern = RegExp(r'^[a-f0-9]{40}$');

/// The two trusted checks and encoded size of a canonical PNG representation.
typedef RuntimePngPin = ({String pixelsSha256, String fileSha256, int length});

/// An ordinary reviewed file, plus its canonical representation for PNG tiles.
typedef RuntimeArtworkOutput = ({String originalSha256, RuntimePngPin? png});

/// One exact source carrier and its authorized representations.
class RuntimeArtworkSource {
  const RuntimeArtworkSource._({
    required this.path,
    required this.uri,
    required this.sha256,
    required this.png,
  });

  /// Validates a source record and its explicitly reviewed representation.
  factory RuntimeArtworkSource.fromRecord(
    Map<String, dynamic> record, {
    required bool tile,
    RuntimePngPin? png,
  }) {
    final path = _path(record['path']);
    if (tile != (png != null)) _invalid('missing or unexpected PNG pin $path');
    return RuntimeArtworkSource._(
      path: path,
      uri: _carrier(record, path, tile: tile),
      sha256: _sha(record['sha256'], path),
      png: png,
    );
  }

  /// The logical name that preparation passes to its source reader.
  final String path;

  /// The reviewed HTTPS URL for this path.
  final Uri uri;

  /// The original bytes' SHA-256, also the local cache key.
  final String sha256;

  /// Canonical admission data for a PNG; null for an exact-only SVG.
  final RuntimePngPin? png;
}

/// The preparation inputs and full expected output closure of a single map.
class RuntimeArtworkMap {
  RuntimeArtworkMap._(
    this.id,
    this.record,
    this.calibration,
    this.svgRecord,
    Map<String, RuntimeArtworkSource> sources,
    Map<String, RuntimeArtworkOutput> outputs,
  ) : sources = Map.unmodifiable(sources),
      outputs = Map.unmodifiable(outputs);

  /// The release's map identifier.
  final String id;

  /// The complete released map record, including non-artwork metadata.
  final Map<String, dynamic> record;

  /// The original, frozen starting point for scene preparation.
  final Map<String, dynamic> calibration;

  /// The released source attribution record for the map's vector input.
  final Map<String, dynamic>? svgRecord;

  /// The only logical source paths preparation may read for this map.
  final Map<String, RuntimeArtworkSource> sources;

  /// The complete output oracle, including compiled vectors and witnesses.
  final Map<String, RuntimeArtworkOutput> outputs;
}

/// The released artwork inputs and output oracles, independent of Flutter.
class RuntimeArtworkPlan {
  RuntimeArtworkPlan._(
    this.version,
    this.vectorFormat,
    this.metadata,
    Map<String, RuntimeArtworkMap> maps,
    Map<String, RuntimeArtworkSource> sourcesByHash,
  ) : maps = Map.unmodifiable(maps),
      sourcesByHash = Map.unmodifiable(sourcesByHash);

  /// The active release identity.
  final String version;

  /// The release's compiled vector format.
  final int vectorFormat;

  /// Bundled frozen interactive metadata; never fetched during installation.
  final List<dynamic> metadata;

  /// The per-map install plans in release order.
  final Map<String, RuntimeArtworkMap> maps;

  /// The lexically first required carrier for each original file hash.
  final Map<String, RuntimeArtworkSource> sourcesByHash;

  /// Loads a plan from trusted release assets, without reading any artwork.
  ///
  /// Throws [FormatException] before any acquisition for incomplete plans,
  /// foreign paths, unsupported codecs, or unauthorized source URLs.
  static Future<RuntimeArtworkPlan> load(
    Future<Uint8List> Function(String) read,
  ) async {
    final pointer = _object(await _readJson(read, _pointerPath), _pointerPath);
    final version = _sha(pointer['version'], _pointerPath);
    final manifestPath = 'versions/$version/manifest.json';
    if (pointer['schemaVersion'] != 1 || pointer['manifest'] != manifestPath) {
      _invalid('active artwork pointer');
    }
    final root = '${_mapRoot}versions/$version/';
    final manifestBytes = await _read(
      read,
      '$_mapRoot$manifestPath',
      limit: runtimeArtworkManifestLimit,
    );
    if (sha256.convert(manifestBytes).toString() != version) {
      _invalid('active artwork manifest hash $manifestPath');
    }
    final manifest = _object(
      jsonDecode(utf8.decode(manifestBytes)),
      manifestPath,
    );
    if (manifest['schemaVersion'] != 1 ||
        manifest['preparationVersion'] != preparedPackVersion ||
        manifest[mapArtworkStorageKey] != mapArtworkDownloaded ||
        manifest['vectorsCompiled'] != true ||
        manifest['vectorCodecFormat'] != preparedVectorCodecFormat) {
      _invalid('unsupported artwork manifest format');
    }
    final expected = <String, String>{};
    for (final item in _list(manifest['outputs'], 'manifest outputs')) {
      final entry = _object(item, 'manifest output');
      final path = _path(entry['path']);
      if (expected.containsKey(path)) _invalid('duplicate output $path');
      expected[path] = _sha(entry['sha256'], path);
    }
    Future<Object?> control(String path) async {
      final bytes = await _read(read, '$root$path');
      if (sha256.convert(bytes).toString() != expected[path]) {
        _invalid('control hash $path');
      }
      return jsonDecode(utf8.decode(bytes));
    }

    final supported = _list(manifest['supportedMapIds'], 'supported maps');
    _requireMapIds(supported);
    final index = _object(
      await control('evidence/sources.json'),
      'the artwork source index',
    );
    if (index['schemaVersion'] != 1) _invalid('artwork source index version');
    final indexed = <String, Map<String, dynamic>>{};
    for (final item in _list(index['sources'], 'indexed sources')) {
      final entry = _object(item, 'indexed source');
      final path = _path(entry['path']);
      _sha(entry['sha256'], path);
      if (indexed.containsKey(path)) _invalid('duplicate source $path');
      indexed[path] = entry;
    }

    Future<Object?> frozenJson(String path) {
      if (expected['evidence/$path'] != indexed[path]?['sha256']) {
        _invalid('unbound frozen control input $path');
      }
      return control('evidence/$path');
    }

    final calibration = _object(
      await frozenJson(_calibrationPath),
      _calibrationPath,
    );
    final calibrated = _indexMaps(calibration['maps']);
    final records = _indexMaps(manifest['maps']);
    final metadata = _list(await frozenJson(_metadataPath), _metadataPath);
    final pins = parseRuntimePngPins(await control(mapPngPinsPath));

    final usedOutputs = <String>{};
    final paths = <String, RuntimeArtworkSource>{};
    final maps = <String, RuntimeArtworkMap>{};
    for (final MapEntry(key: id, value: record) in records.entries) {
      final local = calibrated[id]!;
      if (local['sourceKey'] != record['sourceKey'] ||
          local['kind'] != record['kind']) {
        _invalid('$id calibration identity');
      }
      final sources = <String, RuntimeArtworkSource>{};
      final outputs = <String, RuntimeArtworkOutput>{};

      RuntimeArtworkSource addSource(String path, {required bool tile}) {
        if (sources.containsKey(path)) _invalid('$id duplicate input $path');
        final entry = indexed[path] ?? _invalid('unindexed input $path');
        final digest = _sha(entry['sha256'], path);
        final source = RuntimeArtworkSource.fromRecord(
          entry,
          tile: tile,
          png: tile ? pins[digest] : null,
        );
        sources[path] = source;
        paths[path] = source;
        return source;
      }

      void output(
        String path, [
        RuntimeArtworkSource? tile,
        bool shared = false,
      ]) {
        final hash = expected[path] ?? _invalid('unlisted output $path');
        if (tile != null && tile.sha256 != hash) {
          _invalid('unbound raster output $path');
        }
        final firstMapUse = usedOutputs.add(path);
        if ((!firstMapUse || outputs.containsKey(path)) && !shared) {
          _invalid('duplicate output $path');
        }
        outputs[path] = (originalSha256: hash, png: tile?.png);
      }

      void tiles(Object? value, String grid, String outputRoot) {
        final seen = <(int, int)>{};
        for (final item in _list(value, '$id/$grid tile inventory')) {
          final tile = _object(item, 'tile');
          final x = tile['x'];
          final y = tile['y'];
          if (x is! int ||
              y is! int ||
              x < 0 ||
              y < 0 ||
              x >= 16 ||
              y >= 16 ||
              !seen.add((x, y))) {
            _invalid('$id/$grid tile coordinate');
          }
          final path = rawTilePath(id, grid, x, y);
          if (tile['sourcePath'] != path) _invalid('$path source identity');
          final source = addSource(path, tile: true);
          if (tile['sourceSha256'] != source.sha256) {
            _invalid('$path source hash');
          }
          switch (tile['empty']) {
            case true when !tile.containsKey('path'):
              output('evidence/tile-alpha/${source.sha256}.png', source, true);
            case false when tile['path'] == '$outputRoot/$x/$y.png':
              output('$outputRoot/$x/$y.png', source);
            default:
              _invalid('$path output path');
          }
        }
        if (seen.length != 16 * 16) {
          _invalid('$id/$grid incomplete tile inventory');
        }
      }

      Map<String, dynamic>? svgRecord;
      if (record['kind'] == 'vector') {
        final path = _path(record['sourceSvgPath'] ?? vectorSourcePath);
        if (!path.endsWith('.svg') ||
            (local['sourceSvgPath'] ?? vectorSourcePath) != path) {
          _invalid('$id SVG path');
        }
        addSource(path, tile: false);
        svgRecord = indexed[path]!;
      } else if (record['kind'] != 'raster') {
        _invalid('$id artwork kind');
      }
      for (final item in _list(record['floors'], '$id floors')) {
        final floor = _object(item, '$id floor');
        final floorId = _part(floor['id']);
        final artwork = _object(floor['artwork'], '$id/$floorId artwork');
        if (artwork.containsKey('tiles')) {
          tiles(artwork['tiles'], floorId, 'artwork/$id/$floorId');
          continue;
        }
        if (svgRecord == null) _invalid('$id/$floorId vector input');
        for (final raw in _list(
          artwork['components'],
          '$id/$floorId components',
        )) {
          final component = _object(raw, 'vector component');
          final part = _part(component['id']);
          for (final (key, suffix) in const [
            ('path', '.vec'),
            ('sourceSvg', '.svg'),
            ('compilerSvg', '.compiler.svg'),
          ]) {
            final path = 'artwork/$id/$part$suffix';
            if (component[key] != path) _invalid('$id vector $key');
            output(path);
          }
        }
      }
      for (final item in _list(
        record['rasterDependencies'] ?? const [],
        '$id dependencies',
      )) {
        final dep = _object(item, '$id dependency');
        final name = _part(dep['id']);
        tiles(
          _object(dep['artwork'], '$id/$name artwork')['tiles'],
          'dependency-$name',
          'artwork/dependencies/$id/$name',
        );
      }
      if (sources.isEmpty || outputs.isEmpty) {
        _invalid('$id empty artwork plan');
      }
      maps[id] = RuntimeArtworkMap._(
        id,
        record,
        local,
        svgRecord,
        sources,
        outputs,
      );
    }
    if (paths.length > _pathLimit ||
        usedOutputs.length > _pathLimit ||
        expected.keys.any(
          (path) =>
              (path.startsWith('artwork/') ||
                  path.startsWith('evidence/tile-alpha/')) &&
              !usedOutputs.contains(path),
        )) {
      _invalid('unbounded or incomplete artwork closure');
    }
    final carriers = artworkSourceCarriers(paths);
    if (carriers.values.where((source) => source.png != null).length !=
        pins.length) {
      _invalid('extraneous canonical PNG pins');
    }
    return RuntimeArtworkPlan._(
      version,
      preparedVectorCodecFormat,
      metadata,
      maps,
      carriers,
    );
  }
}

/// Chooses one lexically stable, reviewed carrier for each original digest.
Map<String, RuntimeArtworkSource> artworkSourceCarriers(
  Map<String, RuntimeArtworkSource> sources,
) {
  final carriers = <String, RuntimeArtworkSource>{};
  for (final path in sources.keys.toList()..sort()) {
    final source = sources[path]!;
    final first = carriers.putIfAbsent(source.sha256, () => source);
    if (source.png != first.png) {
      _invalid('ambiguous artwork representation $path');
    }
  }
  return carriers;
}

/// Reads the versioned table of additional PNG representations.
Map<String, RuntimePngPin> parseRuntimePngPins(Object? raw) {
  final table = _object(raw, 'canonical PNG table');
  if (table['schemaVersion'] != 1) {
    _invalid('canonical PNG table version');
  }
  final pins = <String, RuntimePngPin>{};
  for (final item in _list(table['pins'], 'canonical PNG pins')) {
    final row = _object(item, 'canonical PNG pin');
    final original = _sha(row['original'], 'original PNG');
    final length = row['length'];
    if (length is! int ||
        length <= 0 ||
        length > runtimeArtworkBodyLimit ||
        pins.containsKey(original)) {
      _invalid('canonical PNG entry $original');
    }
    pins[original] = (
      pixelsSha256: _sha(row['pixels'], 'canonical pixels'),
      fileSha256: _sha(row['file'], 'canonical file'),
      length: length,
    );
  }
  return pins;
}

Uri _carrier(Map<String, dynamic> entry, String path, {required bool tile}) {
  final value = tile ? entry['url'] : entry['repositoryUrl'] ?? entry['url'];
  if (value is! String) _invalid('unapproved source carrier $path');
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.hasPort ||
      uri.hasQuery ||
      uri.hasFragment ||
      !value.startsWith('https://${uri.host}/') ||
      uri.host != (tile ? 'assets.tarkov.dev' : 'raw.githubusercontent.com') ||
      !uri.path.endsWith(tile ? '.png' : '.svg')) {
    _invalid('unapproved source carrier $path');
  }
  if (!tile) {
    final rev = entry['repositoryRevision'];
    if (uri.pathSegments case [_, _, final String gitRev, _, ...]
        when gitRev == rev && _revisionPattern.hasMatch(gitRev)) {
      return uri;
    }
    _invalid('unlocked SVG revision $path');
  }
  return uri;
}

Map<String, Map<String, dynamic>> _indexMaps(Object? raw) {
  final maps = <String, Map<String, dynamic>>{};
  for (final item in _list(raw, 'maps')) {
    final map = _object(item, 'map record');
    final id = _part(map['id']);
    if (maps.containsKey(id)) _invalid('duplicate map $id');
    maps[id] = map;
  }
  _requireMapIds(maps.keys);
  return maps;
}

void _requireMapIds(Iterable<dynamic> ids) {
  final unique = ids.toSet();
  if (unique.length != supportedMaps.length ||
      ids.length != unique.length ||
      !unique.containsAll(supportedMaps)) {
    _invalid('incomplete supported-map closure');
  }
}

Future<Uint8List> _read(
  Future<Uint8List> Function(String) read,
  String path, {
  int limit = runtimeArtworkControlLimit,
}) async {
  final bytes = await read(path);
  if (bytes.length > limit) _invalid('$path exceeds its byte limit');
  return bytes;
}

Future<Object?> _readJson(
  Future<Uint8List> Function(String) read,
  String path, {
  int limit = runtimeArtworkControlLimit,
}) async => jsonDecode(utf8.decode(await _read(read, path, limit: limit)));

Map<String, dynamic> _object(Object? value, String name) =>
    value is Map<String, dynamic> ? value : _invalid('$name is not an object');

List<dynamic> _list(Object? value, String name) =>
    value is List<dynamic> ? value : _invalid('$name is not a list');

String _sha(Object? value, String name) =>
    value is String && _hashPattern.hasMatch(value)
    ? value
    : _invalid('$name SHA-256');

String _part(Object? value) {
  final part = _path(value);
  if (part.contains('/')) _invalid('unsafe path segment $part');
  return part;
}

String _path(Object? value) {
  if (value is! String ||
      value.contains('\\') ||
      value.contains(':') ||
      value
          .split('/')
          .any((part) => part.isEmpty || part == '.' || part == '..')) {
    _invalid('unsafe path $value');
  }
  return value;
}

Never _invalid(String reason) =>
    throw FormatException('Invalid map artwork plan: $reason');
