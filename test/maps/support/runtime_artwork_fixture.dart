import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:crypto/crypto.dart';
import 'package:targrid/domain/settings.dart' show supportedMaps;
import 'package:targrid/maps/artwork_geometry.dart';
import 'package:targrid/maps/artwork_prepare.dart';
import 'package:targrid/maps/downloaded_map_pack.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';

Uint8List testRgbaPng(Uint8List rgba) {
  const side = 256;
  const row = side * 4;
  final header = ByteData(13)
    ..setUint32(0, side)
    ..setUint32(4, side)
    ..setUint8(8, 8)
    ..setUint8(9, 6);
  final data = Uint8List((row + 1) * side);
  for (var y = 0; y < side; y++) {
    data.setRange(y * (row + 1) + 1, (y + 1) * (row + 1), rgba, y * row);
  }
  final out = BytesBuilder(copy: false)..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String tag, List<int> bytes) {
    final type = ascii.encode(tag);
    out
      ..add((ByteData(4)..setUint32(0, bytes.length)).buffer.asUint8List())
      ..add(type)
      ..add(bytes)
      ..add(
        (ByteData(
          4,
        )..setUint32(0, getCrc32(bytes, getCrc32(type)))).buffer.asUint8List(),
      );
  }

  chunk('IHDR', header.buffer.asUint8List());
  chunk('IDAT', ZLibEncoder(level: 1).convert(data));
  chunk('IEND', const []);
  return out.takeBytes();
}

String fixtureSha(List<int> bytes) => sha256.convert(bytes).toString();

Future<({RuntimeArtworkPlan plan, Map<Uri, Uint8List> originals})>
syntheticArtwork({int revision = 1}) async {
  const gitRev = '1111111111111111111111111111111111111111';
  const bounds = [
    [0, 0],
    [100, 100],
  ];
  const affine = [1, 0, 1, 0];
  const rect = '<rect width="8" height="8" fill="#223344"/>';
  final locals = <Map<String, Object?>>[];
  final metadata = <Map<String, Object?>>[];
  final sources = <Map<String, Object?>>[];
  final files = <String, Uint8List>{};
  final inputs = <String, ArtworkInput>{};
  final urls = <Uri, Uint8List>{};
  final outputs = <String, Uint8List>{};
  final pngPins = <String, Map<String, Object>>{};
  final records = <Map<String, Object?>>[];
  final preparer = MapArtworkPreparer(
    read: (path) async => inputs[path]!,
    write: (path, data) async {
      outputs[path] = data;
    },
  );

  Map<String, Object?> add(String path, String url, Uint8List bytes) {
    final hash = fixtureSha(bytes);
    final source = {'path': path, 'url': url, 'sha256': hash};
    sources.add(source);
    inputs[path] = (bytes: bytes, originalSha256: hash);
    urls[Uri.parse(url)] = bytes;
    return source;
  }

  for (final id in [
    'factory',
    'customs',
    ...supportedMaps.where((id) => id != 'factory' && id != 'customs'),
  ]) {
    final raster = id == 'customs';
    final local = <String, Object?>{
      'id': id,
      'name': id,
      'sourceKey': id,
      'kind': raster ? 'raster' : 'vector',
      'geometry': {
        'bounds': bounds,
        'affine': affine,
        'rotation': 0,
        'projection': 'bounds-normalized',
        'pinFrame': id == 'thelab'
            ? 'labs-native-normalized'
            : 'legacy-normalized',
        'coordinateRevision': id == 'thelab' ? 1 : 0,
      },
      'artworkFrame': raster
          ? {
              'width': 4096,
              'height': 4096,
              'nativeTilePixels': 256,
              'tileStride': 256,
              'tileImageExtent': 256,
            }
          : {
              'width': 8.0,
              'height': 8.0,
              'viewBox': [0.0, 0.0, 8.0, 8.0],
            },
      'floors': [
        <String, Object?>{
          'id': 'Base',
          'base': true,
          'manual': true,
          'attachedIds': <String>[],
          if (raster) 'sourceTileUrl': 'tiles',
        },
      ],
      if (!raster) 'sourceSvgPath': '$id.svg',
    };
    locals.add(local);
    final upstream = {
      'key': id,
      'projection': 'interactive',
      'bounds': bounds,
      'coordinateRotation': 0,
      'transform': affine,
      if (raster) 'tilePath': 'tiles' else 'svgLayer': 'Base',
    };
    metadata.add({
      'normalizedName': id,
      'maps': [upstream],
    });
    Map<String, Object?>? svg;
    if (raster) {
      final blank = testRgbaPng(Uint8List(256 * 256 * 4));
      final rgb = Uint8List(256 * 256 * 4)
        ..setAll(0, [21 + revision, 42, 63, 255]);
      final tile = testRgbaPng(rgb);
      for (final data in [blank, tile]) {
        final pin = deriveRuntimePng(data).pin;
        final hash = fixtureSha(data);
        pngPins[hash] = {
          'original': hash,
          'pixels': pin.pixelsSha256,
          'file': pin.fileSha256,
          'length': pin.length,
        };
      }
      for (var x = 0; x < 16; x++) {
        for (var y = 0; y < 16; y++) {
          final path = rawTilePath(id, 'Base', x, y);
          add(
            path,
            'https://assets.tarkov.dev/$path',
            x == 0 && y == 0 ? tile : blank,
          );
        }
      }
    } else {
      final color = fixtureSha(
        utf8.encode('$id${id == 'factory' ? revision : ''}'),
      ).substring(0, 6);
      final input = utf8.encode(
        '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8" viewBox="0 0 8 8"><g id="Base">$rect<rect width="4" height="4" fill="#$color"/></g></svg>',
      );
      svg = add(
        '$id.svg',
        'https://raw.githubusercontent.com/fixture/art/$gitRev/$id.svg',
        input,
      );
      svg['repositoryRevision'] = gitRev;
    }
    final prepared = await preparer.prepare(local, metadata, svgSource: svg);
    records.add({...prepared.record, 'markers': [], 'labels': []});
  }
  final calibrationBytes = utf8.encode(jsonEncode({'maps': locals}));
  final metadataBytes = utf8.encode(jsonEncode(metadata));
  files['evidence/calibration.json'] = calibrationBytes;
  files['evidence/metadata/maps.json'] = metadataBytes;
  for (final (path, bytes) in [
    ('calibration.json', calibrationBytes),
    ('metadata/maps.json', metadataBytes),
  ]) {
    sources.add({'path': path, 'sha256': fixtureSha(bytes)});
  }
  void jsonFile(String path, Object body) =>
      files[path] = utf8.encode(jsonEncode(body));
  jsonFile('evidence/sources.json', {'schemaVersion': 1, 'sources': sources});
  jsonFile(mapPngPinsPath, {
    'schemaVersion': 1,
    'pins': pngPins.values.toList(),
  });
  jsonFile('manifest.json', {
    'schemaVersion': 1,
    'preparationVersion': 5,
    mapArtworkStorageKey: mapArtworkDownloaded,
    'vectorsCompiled': true,
    'vectorCodecFormat': 1,
    'supportedMapIds': supportedMaps.toList(),
    'maps': records,
    'outputs': [
      for (final entry in outputs.entries)
        {'path': entry.key, 'sha256': fixtureSha(entry.value)},
      for (final entry in files.entries)
        {'path': entry.key, 'sha256': fixtureSha(entry.value)},
    ],
  });
  final version = fixtureSha(files['manifest.json']!);
  final root = 'assets/maps/versions/$version/';
  final generation = {
    for (final entry in files.entries) '$root${entry.key}': entry.value,
  };
  jsonFile('assets/maps/active.json', {
    'schemaVersion': 1,
    'version': version,
    'manifest': 'versions/$version/manifest.json',
  });
  return (
    plan: await RuntimeArtworkPlan.load(
      (path) async => (generation[path] ?? files[path])!,
    ),
    originals: urls,
  );
}
