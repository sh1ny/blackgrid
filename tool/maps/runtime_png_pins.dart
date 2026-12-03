import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';

/// Derives pin metadata and scratch canonical files from the active fixture.
///
/// Run with a fresh absolute scratch directory. Independently compare the
/// canonical PNGs with the original fixture before replacing [runtimeArtworkPngPinsPath].
Future<void> main(List<String> args) async {
  if (args.length != 1 || !Directory(args.single).isAbsolute) {
    throw ArgumentError('Provide a fresh absolute scratch directory');
  }
  final destination = Directory(args.single);
  if (await destination.exists()) {
    throw ArgumentError('Scratch directory exists');
  }
  final active = jsonDecode(
    await File('assets/maps/active.json').readAsString(),
  ) as Map<String, dynamic>;
  final version = active['version'] as String;
  final source = 'assets/maps/versions/$version';
  final manifest = jsonDecode(
    await File('$source/manifest.json').readAsString(),
  ) as Map<String, dynamic>;
  final carriers = <String, String>{};
  for (final item
      in (manifest['outputs'] as List).cast<Map<String, dynamic>>()) {
    final path = item['path'] as String;
    if (path.endsWith('.png') &&
        (path.startsWith('artwork/') ||
            path.startsWith('evidence/tile-alpha/'))) {
      carriers.putIfAbsent(item['sha256'] as String, () => path);
    }
  }
  await destination.create();
  final rows = <Map<String, Object>>[];
  for (final original in carriers.keys.toList()..sort()) {
    final path = carriers[original]!;
    final input = await File('$source/$path').readAsBytes();
    if (sha256.convert(input).toString() != original) {
      throw FormatException('Committed PNG differs from its manifest: $path');
    }
    final result = deriveRuntimePng(input);
    await File('${destination.path}/${result.pin.fileSha256}.png')
        .writeAsBytes(result.bytes);
    rows.add({
      'original': original,
      'pixels': result.pin.pixelsSha256,
      'file': result.pin.fileSha256,
      'length': result.pin.length,
    });
  }
  await File('${destination.path}/runtime-png-pins.json').writeAsString(
    '{"schemaVersion":1,"pack":${jsonEncode(version)},"pins":[\n'
    '${rows.map(jsonEncode).join(',\n')}\n]}\n',
  );
  stdout.writeln('Derived ${rows.length} PNG pins from $version.');
}
