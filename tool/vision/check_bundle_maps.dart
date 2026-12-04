import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:targrid/maps/downloaded_map_pack.dart';
import 'package:targrid/maps/prepared_map.dart'
    show preparedPackVersion, preparedVectorCodecFormat;
import 'package:targrid/maps/runtime_artwork_plan.dart'
    show runtimeArtworkControlLimit, runtimeArtworkManifestLimit;

const _bundleMaps = 'data/flutter_assets/assets/maps/';
final _digest = RegExp(r'^[a-f0-9]{64}$');
final _artExtension = RegExp(
  r'\.(?:png|svg|svgz|vec|jpe?g|webp|gif|bmp|tiff?)$',
  caseSensitive: false,
);
final _svg = RegExp(r'<svg(?:\s|/?>)', caseSensitive: false);

/// The bundle must carry the checkout's exact active controls and no map art.
///
/// [verifiedDrawing] identifies project-owned drawings checked separately by the
/// marker and logo gates. It cannot authorize anything under the map namespace.
List<String> downloadedMapBundleFailures({
  required String bundleRoot,
  required Iterable<FileSystemEntity> entries,
  required Directory checkout,
  required bool Function(String path) verifiedDrawing,
}) {
  final expected = _expectedControls(checkout);
  final failures = <String>[];
  for (final entity in entries) {
    if (entity is Directory) continue;
    final path = entity.absolute.path
        .replaceAll('\\', '/')
        .substring(bundleRoot.length + 1);
    if (path.toLowerCase().startsWith(_bundleMaps)) {
      final hash = expected.remove(path);
      if (hash == null || entity is! File) {
        failures.add('$path is not an allowed map control');
      } else {
        final limit = path.endsWith('/manifest.json')
            ? runtimeArtworkManifestLimit
            : runtimeArtworkControlLimit;
        if (_sha(_read(entity, limit)) != hash) {
          failures.add('$path differs from the active map control');
        }
      }
    } else if (entity is Link) {
      failures.add('$path is a link; bundled artwork must be auditable');
    } else if (entity is File &&
        !verifiedDrawing(path) &&
        (_artExtension.hasMatch(path) || _hasArtworkSignature(entity))) {
      failures.add('$path is unexpected artwork');
    }
  }
  for (final path in expected.keys) {
    failures.add('$path is missing');
  }
  return failures;
}

Map<String, String> _expectedControls(Directory checkout) {
  final pointer = _read(
    File('${checkout.path}/active.json'),
    runtimeArtworkControlLimit,
  );
  final active = jsonDecode(utf8.decode(pointer));
  if (active is! Map ||
      active['schemaVersion'] != 1 ||
      active['version'] is! String ||
      !_digest.hasMatch(active['version'] as String)) {
    throw const FormatException('Checkout has no valid active map pointer');
  }
  final id = active['version'] as String;
  final generation = 'versions/$id';
  final manifestPath = '$generation/manifest.json';
  if (active['manifest'] != manifestPath) {
    throw const FormatException('Checkout map pointer escapes its generation');
  }
  final bytes = _read(
    File('${checkout.path}/$manifestPath'),
    runtimeArtworkManifestLimit,
  );
  if (_sha(bytes) != id) {
    throw const FormatException(
      'Checkout map manifest hash does not match the pointer',
    );
  }
  final manifest = jsonDecode(utf8.decode(bytes));
  if (manifest is! Map ||
      manifest['schemaVersion'] != 1 ||
      manifest['preparationVersion'] != preparedPackVersion ||
      manifest['vectorCodecFormat'] != preparedVectorCodecFormat ||
      manifest['vectorsCompiled'] != true ||
      manifest[mapArtworkStorageKey] != mapArtworkDownloaded) {
    throw const FormatException(
      'Checkout does not describe downloadable map artwork',
    );
  }
  return {
    '${_bundleMaps}active.json': _sha(pointer),
    '$_bundleMaps$manifestPath': id,
    for (final row in downloadedMapControlRows(manifest['outputs']))
      '$_bundleMaps$generation/${row['path']}': row['sha256']!,
  };
}

Uint8List _read(File file, int maximum) {
  if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw FormatException('Missing or unsafe map control ${file.path}');
  }
  final handle = file.openSync();
  try {
    final length = handle.lengthSync();
    if (length > maximum) {
      throw FormatException('Map control exceeds size limit: ${file.path}');
    }
    final bytes = handle.readSync(length);
    if (bytes.length != length || handle.readByteSync() != -1) {
      throw FormatException(
        'Map control changed during bundle verification: ${file.path}',
      );
    }
    return bytes;
  } finally {
    handle.closeSync();
  }
}

bool _hasArtworkSignature(File file) {
  final handle = file.openSync();
  final Uint8List prefix;
  try {
    prefix = handle.readSync(4096);
  } finally {
    handle.closeSync();
  }
  bool starts(List<int> magic) {
    if (prefix.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (prefix[i] != magic[i]) return false;
    }
    return true;
  }

  if (starts(const [137, 80, 78, 71, 13, 10, 26, 10]) ||
      starts(const [0x62, 0x2d, 0x88, 0])) {
    return true;
  }
  // SVG may start with a BOM, XML declaration or comment. The pinned source
  // and compiler formats use UTF-8. Avoid decoding every DLL/font prefix.
  return prefix.contains(0x3c) &&
      _svg.hasMatch(utf8.decode(prefix, allowMalformed: true));
}

String _sha(List<int> bytes) => sha256.convert(bytes).toString();
