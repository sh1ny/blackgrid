import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:targrid/maps/live_map_normalizer.dart' show canonicalJson;
import 'package:targrid/maps/runtime_artwork_cache.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';

import 'pinned_artwork.dart';

/// Derives a review document, without writing the active plan or cache.
///
/// Both modes verify the canonical pixels with Pillow before printing a pin.
/// For new art, obtain the exact originals independently of CDN substitution.
Future<void> main(List<String> args) async {
  const usage =
      'Usage (requires Python with Pillow):\n'
      '  dart run tool/maps/runtime_png_pins.dart originals <source-records.json> <originals-by-sha256-dir>\n'
      '  dart run tool/maps/runtime_png_pins.dart encoder <pack-root> <verified-source-cache-dir>\n'
      'Review the emitted JSON before passing it to artwork-refresh and artwork-publish.';
  if (args.length != 3 ||
      (args.first != 'originals' && args.first != 'encoder')) {
    throw const FormatException(usage);
  }
  final encoderOnly = args.first == 'encoder';
  final originals = Directory(args[2]);
  final work = await Directory.systemTemp.createTemp('proof-map-png-');
  final proof = File('${work.path}/proof.jsonl').openWrite();
  var proofClosed = false;
  final pins = <String, Map<String, Object>>{};
  final records = <Map<String, dynamic>>[];
  try {
    Future<RuntimePngPin> record(
      String original,
      Uint8List bytes, {
      RuntimePngPin? previous,
    }) async {
      final result = deriveRuntimePng(bytes);
      if (previous != null &&
          previous.pixelsSha256 != result.pin.pixelsSha256) {
        throw FormatException(
          'Encoder migration changed reviewed pixels for $original',
        );
      }
      if (previous != result.pin) {
        final left = '${work.path}/$original.in.png';
        final right = '${work.path}/$original.out.png';
        await File(left).writeAsBytes(bytes);
        await File(right).writeAsBytes(result.bytes);
        proof.writeln(jsonEncode([left, right, result.pin.pixelsSha256]));
        pins[original] = {
          'original': original,
          'pixels': result.pin.pixelsSha256,
          'file': result.pin.fileSha256,
          'length': result.pin.length,
        };
      }
      return result.pin;
    }

    if (encoderOnly) {
      final plan = await readPinnedArtworkPlan(Directory(args[1]));
      final acquisition = PinnedArtworkInputs(
        directory: originals,
        cacheOnly: true,
      );
      await acquisition.withLockedCache((cache) async {
        for (final source in plan.sourcesByHash.values) {
          if (source.png case final pin?) {
            final checked = await readArtworkForEncoderMigration(cache, source);
            await record(source.sha256, checked.bytes, previous: pin);
          }
        }
      });
    } else {
      final raw = jsonDecode(
        utf8.decode(
          await readBoundedArtworkFile(
            File(args[1]),
            limit: runtimeArtworkControlLimit,
          ),
        ),
      );
      if (raw is! List) {
        throw const FormatException(
          'Expected an array of reviewed source records',
        );
      }
      final paths = <String>{};
      final known = <String, RuntimePngPin>{};
      for (final row in raw) {
        if (row is! Map<String, dynamic> ||
            row['sha256'] is! String ||
            !RegExp(r'^[a-f0-9]{64}$').hasMatch(row['sha256'] as String) ||
            row['path'] is! String ||
            !(row['path'] as String).startsWith('tiles/') ||
            !paths.add(row['path'] as String) ||
            row['provenance'] is! String ||
            (row['provenance'] as String).trim().isEmpty) {
          throw FormatException('Invalid reviewed original record: $row');
        }
        final hash = row['sha256'] as String;
        var pin = known[hash];
        if (pin == null) {
          final bytes = await readBoundedArtworkFile(
            File('${originals.path}/$hash'),
            limit: runtimeArtworkBodyLimit,
          );
          if (sha256.convert(bytes).toString() != hash) {
            throw FormatException(
              'The exact reviewed original is required: ${row['path']} ($hash)',
            );
          }
          pin = known[hash] = await record(hash, bytes);
        }
        RuntimeArtworkSource.fromRecord(row, tile: true, png: pin);
        records.add(row);
      }
    }
    await proof.close();
    proofClosed = true;
    if (pins.isEmpty) {
      throw const FormatException('No PNG pin changes to review');
    }
    final result = await Process.run('python', [
      '-c',
      _independentProof,
      '${work.path}/proof.jsonl',
    ]);
    if (result.exitCode != 0) {
      throw FormatException(
        'Independent PNG pixel verification failed: ${result.stderr}',
      );
    }
    stdout.write(
      canonicalJson({
        'schemaVersion': 1,
        'encoderMigration': encoderOnly,
        'sources': records,
        'pins': [for (final hash in pins.keys.toList()..sort()) pins[hash]],
      }),
    );
  } finally {
    if (!proofClosed) await proof.close();
    await work.delete(recursive: true);
  }
}

const _independentProof = r'''
import hashlib, json, sys
from PIL import Image

def pixels(filename):
    with Image.open(filename) as im:
        if im.size != (256, 256) or any(k in im.info for k in ('icc_profile', 'gamma', 'srgb', 'chromaticity')):
            raise ValueError(f'Unsupported PNG display metadata: {filename}')
        rgba = bytearray(im.convert('RGBA').tobytes())
    for i in range(3, len(rgba), 4):
        if rgba[i] == 0:
            rgba[i-3:i] = b'\0\0\0'
    return rgba

with open(sys.argv[1], encoding='utf-8') as proof:
    for row in proof:
        original, encoded, pinned = json.loads(row)
        before, after = pixels(original), pixels(encoded)
        if before != after or hashlib.sha256(after).hexdigest() != pinned:
            raise ValueError(f'PNG pixels did not match the reviewed pin: {original}')
''';
