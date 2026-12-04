import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:targrid/application/output_path_guard.dart';
import 'package:targrid/data/conditional_download.dart';
import 'package:targrid/maps/downloaded_map_pack.dart';
import 'package:targrid/maps/runtime_artwork_cache.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart'
    show runtimeArtworkControlLimit;

import 'calibration.dart';
import 'pack.dart';
import 'pinned_artwork.dart';
import 'reviewed_artwork.dart';

import 'package:targrid/maps/live_map_normalizer.dart' show canonicalJson;

const usage = '''Independent offline map preparation (standalone Dart)
  dart run tool/maps/prepare.dart acquire --raw <fresh-directory>
  dart run tool/maps/prepare.dart rebuild --raw <frozen-directory> --candidate <fresh-directory>
  dart run tool/maps/prepare.dart normalize --raw <frozen-directory> --candidate <fresh-directory>
  dart run tool/maps/prepare.dart compile --candidate <normalized-directory>
  dart run tool/maps/prepare.dart validate --candidate <compiled-directory>
  dart run tool/maps/prepare.dart promote --candidate <compiled-directory> --packs <pack-root>
  dart run tool/maps/prepare.dart assets --packs <repo-relative-pack-root>
  dart run tool/maps/prepare.dart check --packs <pack-root> [--cache-only]
  dart run tool/maps/prepare.dart refresh --packs <repo-relative-pack-root> --pubspec <pubspec.yaml> [--reviewed-floor-order]
  dart run tool/maps/prepare.dart artwork-refresh --packs <repo-relative-pack-root> --pubspec <pubspec.yaml> --stage <fresh-directory> [--reviewed <json>] [--reviewed-calibration-update] [--reviewed-source-update]
  dart run tool/maps/prepare.dart artwork-publish --candidate <staged-directory> --packs <repo-relative-pack-root> --pubspec <pubspec.yaml> [--reviewed <json>] [--reviewed-calibration-update] [--reviewed-source-update]

The active v5 download plan carries metadata, source identities and hashes,
not artwork. check and refresh rehash cached inputs and fetch missing or
damaged pinned sources with the same admission rules as the app. A PNG
equivalent must match both the reviewed pixel hash and canonical file pin;
SVGs and vectors must match exact hashes. check --cache-only forbids HTTP.
check proves every canonical PNG pin even on a warm cache, and compares the
reproduced manifest excluding toolchain provenance. Encoder drift requires a
separately reviewed encoder migration; it is not fixed by maps:rebuild.

refresh uses active reviewed pins, calibration and frozen metadata, publishes
only validated controls, and rewrites pubspec.yaml. --reviewed-floor-order
permutes reviewed floors without changing raster paint order. For six-source
metadata renewal, derive FrozenInputs.withMetadata from the verified baseline
and call refreshActive(metadataInputs: ...); the preservation gate rejects
any drift outside those six reviewed source inputs and their derived records.

artwork-refresh builds a fresh art-free stage without modifying the active
pack. It uses the active sources unless given independently reviewed
replacements. The six frozen runtime marker sources are always retained.
artwork-publish independently derives the expected candidate and compares
the exact staged controls and output oracle before publishing a checked copy.
Use the same review flags on both commands. Writers refuse interrupted
promotion state and report which changes took effect before a failure.

The raw acquire, normalize, compile, rebuild and promote commands are for
private materialized fixtures and source work. Bare promote switches only a
private pack's pointer; it cannot overwrite an active downloaded-art pack.
assets prints the exact file declarations for the active pack.
''';

Future<void> main(List<String> arguments) async {
  if (arguments.isEmpty || arguments.singleOrNull == '--help') {
    stdout.write(usage);
    return;
  }
  try {
    await runPrepare(arguments);
  } catch (error) {
    stderr.writeln('Map preparation failed: $error');
    exitCode = 1;
  }
}

/// Runs one preparation operation from command-line [arguments].
///
/// Reads the resolved toolchain from [lockPath] before any write.
/// [candidateParent] is where `refresh` creates its candidate (default `.dart_tool/maps`). Throws
/// on any failure; [main] reports it.
Future<void> runPrepare(
  List<String> arguments, {
  String lockPath = 'pubspec.lock',
  Directory? candidateParent,
}) async {
  Future<Map<String, String>> readToolchain() async =>
      toolchainFromLock(await File(lockPath).readAsString());
  final command = arguments.first;
  final values = <String, String>{};
  final artworkCommand =
      command == 'artwork-refresh' || command == 'artwork-publish';
  String? reviewPath;
  var reviewedCalibrationUpdate = false;
  var reviewedSourceUpdate = false;
  var reviewedFloorOrder = false;
  var cacheOnly = false;
  var i = 1;
  while (i < arguments.length) {
    final key = arguments[i];
    if (key == '--cache-only') {
      if (command != 'check' || cacheOnly) {
        throw const FormatException('--cache-only is valid once on check');
      }
      cacheOnly = true;
      i++;
      continue;
    }
    if (key == '--reviewed-source-update') {
      if (!artworkCommand || reviewedSourceUpdate) {
        throw const FormatException(
          '--reviewed-source-update is valid once on artwork staging or publication',
        );
      }
      reviewedSourceUpdate = true;
      i++;
      continue;
    }
    if (key == '--reviewed-calibration-update') {
      if (!artworkCommand || reviewedCalibrationUpdate) {
        throw const FormatException(
          '--reviewed-calibration-update is valid once on artwork staging or publication',
        );
      }
      reviewedCalibrationUpdate = true;
      i++;
      continue;
    }
    if (key == '--reviewed-floor-order') {
      if (command != 'refresh' || reviewedFloorOrder) {
        throw const FormatException(
          '--reviewed-floor-order is valid once on refresh',
        );
      }
      reviewedFloorOrder = true;
      i++;
      continue;
    }
    if (key == '--reviewed') {
      if (!artworkCommand ||
          reviewPath != null ||
          i + 1 >= arguments.length ||
          arguments[i + 1].startsWith('--')) {
        throw const FormatException(
          '--reviewed takes one independent JSON file on artwork staging or publication',
        );
      }
      reviewPath = arguments[i + 1];
      i += 2;
      continue;
    }
    if (i + 1 >= arguments.length ||
        !key.startsWith('--') ||
        values.containsKey(key)) {
      throw const FormatException('Expected unique --key value arguments');
    }
    values[key] = arguments[i + 1];
    i += 2;
  }
  final required = switch (command) {
    'acquire' => {'--raw'},
    'rebuild' || 'normalize' => {'--raw', '--candidate'},
    'compile' || 'validate' => {'--candidate'},
    'promote' => {'--candidate', '--packs'},
    'assets' || 'check' => {'--packs'},
    'refresh' => {'--packs', '--pubspec'},
    'artwork-refresh' => {'--packs', '--pubspec', '--stage'},
    'artwork-publish' => {'--candidate', '--packs', '--pubspec'},
    _ => throw FormatException('Unknown operation $command'),
  };
  if (values.keys.toSet().difference(required).isNotEmpty ||
      required.difference(values.keys.toSet()).isNotEmpty) {
    throw FormatException(
      'Required arguments for $command: ${required.join(' ')}',
    );
  }
  Future<ReviewedArtwork?> readReview() async {
    if (reviewPath case final path?) {
      final candidate = values['--candidate'] ?? values['--stage']!;
      final unsafe = unsafeOutputReason(
        path,
        protectedDirectories: [candidate, values['--packs']!],
      );
      if (unsafe != null) {
        throw FormatException(
          'Review must be independent of staged and active files: $unsafe',
        );
      }
      return ReviewedArtwork.parse(
        jsonDecode(
          utf8.decode(
            await readBoundedArtworkFile(
              File(path),
              limit: runtimeArtworkControlLimit,
            ),
          ),
        ),
      );
    }
    return null;
  }

  switch (command) {
    case 'acquire':
      await acquireInputs(Directory(values['--raw']!));
    case 'rebuild' || 'normalize':
      final manifest = await rebuildCandidate(
        await FrozenInputs.open(Directory(values['--raw']!)),
        Directory(values['--candidate']!),
        context: MapBuildContext.reviewedConfiguration(),
        compileVectors: command == 'rebuild',
        toolchain: await readToolchain(),
      );
      stdout.write(
        canonicalJson({
          'operation': command,
          'maps': (manifest['maps'] as List).length,
          'vectorsCompiled': manifest['vectorsCompiled'],
        }),
      );
    case 'compile':
      await compileCandidate(
        Directory(values['--candidate']!),
        toolchain: await readToolchain(),
      );
    case 'validate':
      await validateCandidate(Directory(values['--candidate']!));
    case 'promote':
      final packs = Directory(values['--packs']!);
      if (await File('${packs.path}/active.json').exists()) {
        final active = await verifyCommittedGeneration(packs);
        if (active.manifest[mapArtworkStorageKey] == mapArtworkDownloaded) {
          throw const FormatException(
            'Use artwork-publish for a downloaded-art pack',
          );
        }
      }
      final version = await promoteCandidate(
        Directory(values['--candidate']!),
        packs,
      );
      stdout.write(
        canonicalJson({
          'version': version,
          'manifest': 'versions/$version/manifest.json',
        }),
      );
    case 'check':
      stdout.writeln(
        await checkActive(
          Directory(values['--packs']!),
          toolchain: await readToolchain(),
          artworkInputs: PinnedArtworkInputs(cacheOnly: cacheOnly),
        ),
      );
    case 'refresh':
      final result = await refreshActive(
        Directory(values['--packs']!),
        File(values['--pubspec']!),
        toolchain: await readToolchain(),
        assetRoot: values['--packs']!,
        candidateParent: candidateParent,
        reviewedFloorOrder: reviewedFloorOrder
            ? {
                for (final entry in supportedMapSources.entries)
                  entry.key: [
                    for (final floor
                        in calibrationFor(entry.value)['floors'] as List)
                      floor['id'] as String,
                  ],
              }
            : null,
      );
      stdout.writeln('Map pack ${result.id} is now active.');
    case 'artwork-publish':
      final review = await readReview();
      final client = http.Client();
      try {
        final result = await publishStagedCandidate(
          Directory(values['--candidate']!),
          Directory(values['--packs']!),
          File(values['--pubspec']!),
          assetRoot: values['--packs']!,
          reviewedContext: MapBuildContext.reviewedConfiguration(),
          toolchain: await readToolchain(),
          review: review,
          reviewedCalibrationUpdate: reviewedCalibrationUpdate,
          reviewedSourceUpdate: reviewedSourceUpdate,
          fetch: (uri) => _fetchNonArt(client, uri),
        );
        stdout.writeln(
          'Published candidate ${result.id}; staged candidate retained at '
          '${values['--candidate']}.',
        );
      } finally {
        client.close();
      }
    case 'artwork-refresh':
      final review = await readReview();
      final client = http.Client();
      try {
        final result = await stageArtworkRefresh(
          Directory(values['--packs']!),
          File(values['--pubspec']!),
          stage: Directory(values['--stage']!),
          toolchain: await readToolchain(),
          reviewedContext: MapBuildContext.reviewedConfiguration(),
          reviewedCalibrationUpdate: reviewedCalibrationUpdate,
          reviewedSourceUpdate: reviewedSourceUpdate,
          review: review,
          fetch: (uri) => _fetchNonArt(client, uri),
        );
        stdout.writeln('Candidate: ${result.candidate.path}');
        for (final line in result.report.lines) {
          stdout.writeln(line);
        }
        if (result.report.paths.isNotEmpty) {
          stdout.writeln('Changed files:');
          for (final path in result.report.paths) {
            stdout.writeln('  $path');
          }
        }
        if (result.report.valueKeys.isNotEmpty) {
          stdout.writeln('Changed manifest values:');
          for (final key in result.report.valueKeys) {
            stdout.writeln('  $key');
          }
        }
        for (final diagnostic in result.diagnostics) {
          stdout.writeln('Diagnostic: $diagnostic');
        }
        stdout.writeln(
          'Nothing was published. Review and qualify this candidate before any separate publication.',
        );
      } finally {
        client.close();
      }
    case 'assets':
      final root = requireRepoRelativePackRoot(values['--packs']!);
      stdout.writeln('  assets:');
      for (final line in mapPackAssetLines(
        root,
        await preparedAssetDirectories(Directory(root)),
      )) {
        stdout.writeln(line);
      }
  }
}

Future<Uint8List> _fetchNonArt(http.Client client, Uri uri) async {
  final result = await fetchConditionalBytes(
    client,
    uri,
    maxBytes: runtimeArtworkControlLimit,
    timeout: const Duration(seconds: 30),
    accept: '*/*',
    acceptEncoding: 'identity',
    userAgent: mapPreparationUserAgent,
  );
  return (result as DownloadedBody).response.bodyBytes;
}
