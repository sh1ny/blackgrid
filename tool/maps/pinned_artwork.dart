import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:targrid/maps/runtime_artwork_cache.dart';
import 'package:targrid/maps/runtime_artwork_download.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';

/// The verified cache directory restored on hosted CI.
const pinnedArtworkCachePath = '.dart_tool/maps/sources-v1';

/// Reads the same active artwork plan that the player downloads.
Future<RuntimeArtworkPlan> readPinnedArtworkPlan(Directory packs) =>
    RuntimeArtworkPlan.load((path) {
      final relative = path.substring('assets/maps/'.length);
      return readBoundedArtworkFile(
        File('${packs.path}/$relative'),
        limit: relative.endsWith('/manifest.json')
            ? runtimeArtworkManifestLimit
            : runtimeArtworkControlLimit,
      );
    });

/// Shared-cache options for a repository preparation run.
class PinnedArtworkInputs {
  PinnedArtworkInputs({
    Directory? directory,
    this.cacheOnly = false,
    this.client,
  }) : cache = RuntimeArtworkCache(
         directory ?? Directory(pinnedArtworkCachePath),
       );

  /// Rehashed source files indexed by their original digest.
  final RuntimeArtworkCache cache;

  /// Refuse missing or damaged entries, without constructing a transport.
  final bool cacheOnly;

  /// Optional transport for tests. The caller owns it.
  final http.Client? client;

  /// Makes the chosen sources available before building, holding the cache lock
  /// until [build] and all its reads finish. [retain] may also include inactive
  /// pins from an independently reviewed replacement plan.
  Future<T> withSources<T>(
    Map<String, RuntimeArtworkSource> sources,
    Future<T> Function(RuntimeArtworkCache) build, {
    Iterable<String> retain = const [],
    void Function(({int exact, int canonical}))? onVerified,
  }) async {
    Future<void> verify() async {
      final proof = await proveCanonicalPins(sources, cache);
      onVerified?.call(proof);
    }

    if (cacheOnly) {
      await verify();
      return build(cache);
    }
    return withLockedCache((cache) async {
      await cache.prepare({...sources.keys, ...retain});
      final transport = client ?? http.Client();
      final download = RuntimeArtworkDownloader(transport);
      try {
        await download.acquire(
          sources.values,
          cached: cache.contains,
          save: cache.save,
        );
      } on RuntimeArtworkCanonicalMismatch catch (error) {
        throw canonicalPinMismatch(error.path, error.original);
      } finally {
        download.cancel();
        if (client == null) transport.close();
      }
      await verify();
      return build(cache);
    });
  }

  /// Holds the repository cache writer lock while [action] uses its files.
  ///
  /// The action chooses whether to read or update the cache. Taking the lock
  /// does not fetch, prune or authorize any entry.
  Future<T> withLockedCache<T>(
    Future<T> Function(RuntimeArtworkCache cache) action,
  ) async {
    await cache.directory.parent.create(recursive: true);
    final lock = await File('${cache.directory.path}.lock')
        .open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.exclusive);
      return await action(cache);
    } finally {
      await lock.close();
    }
  }
}

/// Reads the prior authorized source without running the current encoder.
///
/// The caller holds the cache lock. If the prior entry is missing or damaged,
/// restore it with the previously approved toolchain before attempting migration.
Future<CheckedArtworkSource> readArtworkForEncoderMigration(
  RuntimeArtworkCache cache,
  RuntimeArtworkSource source,
) async {
  try {
    return await cache.read(source);
  } on Exception catch (error) {
    if (error is! FileSystemException && error is! FormatException) rethrow;
    throw FormatException(
      'Encoder migration needs the verified cached source '
      '${source.path} (${source.sha256}). '
      'Warm the source cache with the previously approved map toolchain '
      'before migrating. $error',
    );
  }
}

/// Proves every distinct input, including a warm canonical representation.
/// Reports independently of whether HTTP or a restored cache supplied the bytes.
Future<({int exact, int canonical})> proveCanonicalPins(
  Map<String, RuntimeArtworkSource> sources,
  RuntimeArtworkCache cache,
) async {
  var exact = 0;
  var canonical = 0;
  if (await FileSystemEntity.type(cache.directory.path, followLinks: false) !=
      FileSystemEntityType.directory) {
    throw FileSystemException(
      'Artwork source cache is missing or unsafe',
      cache.directory.path,
    );
  }
  var total = 0;
  for (final source in sources.values) {
    final checked = await cache.read(source);
    total += checked.bytes.length;
    if (total > runtimeArtworkRunLimit) {
      throw FormatException(
        'Verified source cache exceeds the artwork limit at ${source.path}',
      );
    }
    if (checked.sha256 == source.sha256) {
      exact++;
    } else {
      canonical++;
    }
    if (source.png case final pin?) {
      try {
        canonicalizeRuntimePng(checked.bytes, pin);
      } on RuntimeCanonicalPngMismatch {
        throw canonicalPinMismatch(source.path, source.sha256);
      } on FormatException catch (error) {
        throw FormatException(
          '${source.path} (${source.sha256}): ${error.message}',
        );
      }
    }
  }
  return (exact: exact, canonical: canonical);
}

/// Distinguishes reviewed encoder drift from new, unreviewed pixels.
FormatException canonicalPinMismatch(
  String path,
  String original,
) => FormatException(
  '$path ($original): canonical PNG encoder no longer reproduces the reviewed '
  'file pin; a separately reviewed encoder migration is required.',
);
