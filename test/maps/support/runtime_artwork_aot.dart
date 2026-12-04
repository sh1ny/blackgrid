import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as image;
import 'package:targrid/maps/artwork_prepare.dart' show vectorPayloadFormat;
import 'package:targrid/maps/runtime_artwork_cache.dart';
import 'package:targrid/maps/runtime_artwork_install.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_store.dart';

// The release's decoder is transitively resolved with the compiler.
// ignore: depend_on_referenced_packages
import 'package:vector_graphics_codec/vector_graphics_codec.dart';

import '../../../tool/maps/pinned_artwork.dart';
import 'runtime_artwork_fixture.dart' show fixtureSha, testRgbaPng;

Future<void> main(List<String> args) async {
  final destination = Directory(args.single);
  final plan = await readPinnedArtworkPlan(Directory('assets/maps'));
  final cache = RuntimeArtworkCache(Directory(pinnedArtworkCachePath));
  final proof = await proveCanonicalPins(plan.sourcesByHash, cache);
  final generation = Directory('assets/maps/versions/${plan.version}');
  final actualInputs = <String, String>{};
  final raw = jsonDecode(
    await File('${generation.path}/manifest.json').readAsString(),
  ) as Map;
  final expected = <String, String>{
    for (final entry in (raw['outputs'] as List).cast<Map>())
      if ((entry['path'] as String).startsWith('artwork/') ||
          (entry['path'] as String).startsWith('evidence/tile-alpha/'))
        entry['path'] as String: entry['sha256'] as String,
  };
  if (plan.maps.length != 13 ||
      plan.sourcesByHash.length != 1186 ||
      plan.maps.values.expand((map) => map.sources.values).length != 7434) {
    throw StateError(
      'The qualification plan does not bind the entire committed pack',
    );
  }
  final fullTile = expected.entries.firstWhere(
    (e) => e.key.startsWith('artwork/thelab/') && e.key.endsWith('.png'),
  );
  final replacements = {
    fullTile.value,
    '65d9b3b64a77c00aec4c582fb2577b101010d970923a129e9760c1edbefe2ea8',
  };
  if (!expected.containsValue(replacements.last)) {
    throw StateError(
      'The independently re-encoded witness is no longer planned',
    );
  }
  for (final canonical in [false, true]) {
    final timer = Stopwatch()..start();
    final root = await Directory(
      '${destination.path}/${canonical ? 'reencoded' : 'cache'}',
    ).create();
    final store = RuntimeArtworkStore(root);
    await store.cacheDirectory.create(recursive: true);
    final fakes = <Uri, Uint8List>{};
    for (final source in plan.sourcesByHash.values) {
      final checked = await cache.read(source);
      final bytes = checked.bytes;
      actualInputs[source.sha256] = checked.sha256;
      if (canonical && replacements.contains(source.sha256)) {
        final decoded = image
            .decodePng(bytes)!
            .convert(format: image.Format.uint8, numChannels: 4);
        final rgba = decoded.toUint8List();
        for (var i = 3; i < rgba.length; i += 4) {
          if (rgba[i] == 0) rgba[i - 3] ^= 0x7f;
        }
        final fixture = testRgbaPng(rgba);
        if (fixtureSha(fixture) == source.sha256 ||
            fixtureSha(fixture) == source.png?.fileSha256) {
          throw StateError('Expected an independent re-encoding');
        }
        fakes[source.uri] = fixture;
      } else {
        await File('${store.cacheDirectory.path}/${source.sha256}')
            .writeAsBytes(bytes);
      }
    }
    final client = _Offline(fakes);
    final failed = <String>[];
    final run = await RuntimeArtworkInstaller(store, client).install(
      plan,
      onProgress: (progress) {
        if (progress.stage == RuntimeArtworkStage.failed) {
          failed.add('${progress.mapId}: ${progress.message}');
        }
      },
    );
    if (run != RuntimeArtworkRun.complete ||
        failed.isNotEmpty ||
        client.requests.length != fakes.length ||
        !client.requests.containsAll(fakes.keys)) {
      throw StateError(
        'AOT install: $run, requests ${client.requests}, failures $failed',
      );
    }
    for (final map in plan.maps.values) {
      final choice = await store.resolve(map);
      final installed = choice.generation;
      if (choice.availability != RuntimeArtworkAvailability.current ||
          installed == null) {
        throw StateError('No verified current map: ${map.id}');
      }
      try {
        for (final entry in installed.outputs.entries) {
          final original =
              expected[entry.key] ??
              (throw StateError('Unexpected output ${entry.key}'));
          final input = actualInputs[original];
          final wanted = canonical && replacements.contains(original)
              ? plan.sourcesByHash[original]!.png!.fileSha256
              : input ?? original;
          final bytes = await File('${installed.directory.path}/${entry.key}')
              .readAsBytes();
          if (fixtureSha(bytes) != wanted || entry.value != wanted) {
            throw StateError(
              'Wrong AOT output hash for ${map.id}/${entry.key}',
            );
          }
          if (entry.key.endsWith('.vec')) {
            if (vectorPayloadFormat(bytes, entry.key) !=
                raw['vectorCodecFormat']) {
              throw StateError('Wrong AOT vector format for ${entry.key}');
            }
            VectorGraphicsCodec().decode(ByteData.sublistView(bytes), null);
          }
        }
      } finally {
        await installed.close();
      }
    }
    final actualPaths = <String>{};
    var diskBytes = 0;
    await for (final file in Directory(
      '${root.path}/map-art/maps',
    ).list(recursive: true)) {
      final normalized = file.path.replaceAll('\\', '/');
      if (file is File) diskBytes += await file.length();
      final path = RegExp(
        r'/map-art/maps/[^/]+/[^/]+/((?:artwork|evidence/tile-alpha)/.+)$',
      ).firstMatch(normalized)?.group(1);
      if (file is File && path != null) actualPaths.add(path);
    }
    if (actualPaths.length != expected.length ||
        !actualPaths.containsAll(expected.keys)) {
      throw StateError(
        'AOT output paths do not match the independent manifest',
      );
    }
    if (diskBytes > runtimeArtworkRunLimit) {
      throw StateError(
        'Verified installation exceeded the artwork disk limit: $diskBytes',
      );
    }
    stdout.writeln(
      '${canonical ? 'Re-encoded' : 'Cached'} AOT: 13 maps, ${actualPaths.length} output paths, ${client.requests.length} fake HTTP requests, $diskBytes installed bytes, ${proof.exact} exact and ${proof.canonical} canonical cache sources verified, ${timer.elapsed}.',
    );
  }
}

class _Offline extends http.BaseClient {
  _Offline(this.replacements);
  final Map<Uri, Uint8List> replacements;
  final requests = <Uri>{};
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = replacements[request.url];
    if (!requests.add(request.url) || bytes == null) {
      throw StateError('Unexpected HTTP in AOT proof: ${request.url}');
    }
    return http.StreamedResponse(Stream.value(bytes), 200);
  }
}
