import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'artwork_prepare.dart';
import 'live_map_normalizer.dart' show canonicalJson;
import 'prepared_map.dart' show preparedVectorCodecFormat;
import 'runtime_artwork_plan.dart';

/// The verified artwork inventory of a complete unpublished map.
typedef VerifiedRuntimeArtwork = ({
  Map<String, String> outputs,
  Map<String, String> canonicalSources,
});

/// Prepares one map in [stage] using only verified files in [cache].
///
/// Run this entry point in a disposable isolate. A successful result grants
/// publication eligibility; on failure the caller must discard [stage].
Future<VerifiedRuntimeArtwork> prepareRuntimeArtwork({
  required RuntimeArtworkMap map,
  required List<dynamic> metadata,
  required Directory cache,
  required Directory stage,
  required int vectorFormat,
}) async {
  if (vectorFormat != preparedVectorCodecFormat) {
    throw const FormatException('Unsupported artwork vector format');
  }
  final witnesses = <String, ArtworkInput>{};
  final canonicalSources = <String, String>{};
  final outputs = <String, String>{};
  var remaining = runtimeArtworkRunLimit;
  final preparer = MapArtworkPreparer(
    read: (path) async {
      final source = map.sources[path];
      if (source == null) {
        throw FormatException('Unplanned artwork input: $path');
      }
      final hash = source.sha256;
      if (witnesses[hash] case final verified?) return verified;
      final file = File('${cache.path}/$hash');
      final bytes = await readBoundedArtworkFile(
        file,
        limit: runtimeArtworkBodyLimit,
      );
      final actual = sha256.convert(bytes).toString();
      if (actual != hash) {
        final png = source.png;
        if (png == null ||
            actual != png.fileSha256 ||
            bytes.length != png.length) {
          throw FormatException('Cached artwork hash did not match: $path');
        }
        canonicalSources[hash] = actual;
      }
      final input = (bytes: bytes, originalSha256: hash);
      if (map.outputs.containsKey(emptyTileWitnessPath(hash))) {
        witnesses[hash] = input;
      }
      return input;
    },
    write: (path, bytes) async {
      if (!map.outputs.containsKey(path) || outputs.containsKey(path)) {
        throw FormatException('Unplanned artwork output: $path');
      }
      if (bytes.length > remaining) {
        throw const FormatException('Artwork scratch limit reached');
      }
      remaining -= bytes.length;
      if (path.endsWith('.vec') &&
          vectorPayloadFormat(bytes, path) != vectorFormat) {
        throw FormatException('Unsupported vector format at $path');
      }
      outputs[path] = sha256.convert(bytes).toString();
      final file = File('${stage.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
    },
  );
  final prepared = await preparer.prepare(
    map.calibration,
    metadata,
    svgSource: map.svgRecord,
  );
  verifyRuntimeArtworkCandidate(
    map,
    scene: {
      ...prepared.record,
      'markers': map.record['markers'],
      'labels': map.record['labels'],
    },
    outputs: outputs,
    canonicalSources: canonicalSources,
    vectorFormat: vectorFormat,
  );
  return (outputs: outputs, canonicalSources: canonicalSources);
}

/// Checks that a candidate uses exactly the release's scene and output oracle.
///
/// [canonicalSources] identifies source file hashes that admitted canonical
/// bytes. An exact-source PNG is not permitted to substitute canonical output.
void verifyRuntimeArtworkCandidate(
  RuntimeArtworkMap map, {
  required Map<String, dynamic> scene,
  required Map<String, String> outputs,
  required Map<String, String> canonicalSources,
  required int vectorFormat,
}) {
  if (vectorFormat != preparedVectorCodecFormat ||
      scene.length != map.record.length ||
      map.record.entries.any(
        (entry) =>
            !scene.containsKey(entry.key) ||
            (!identical(scene[entry.key], entry.value) &&
                canonicalJson(scene[entry.key]) != canonicalJson(entry.value)),
      )) {
    throw FormatException(
      '${map.id}: artwork scene or codec differs from the release',
    );
  }
  if (outputs.length != map.outputs.length) {
    throw FormatException(
      '${map.id}: artwork output closure differs from the release',
    );
  }
  final verifiedCanonical = <String>{};
  for (final MapEntry(key: path, value: output) in map.outputs.entries) {
    final replacement = canonicalSources[output.originalSha256];
    if (replacement != null) {
      if (replacement != output.png?.fileSha256) {
        throw FormatException('${map.id}: unapproved canonical output $path');
      }
      verifiedCanonical.add(output.originalSha256);
    }
    if (outputs[path] != (replacement ?? output.originalSha256)) {
      throw FormatException('${map.id}: artwork output hash differs for $path');
    }
  }
  if (verifiedCanonical.length != canonicalSources.length) {
    throw FormatException(
      '${map.id}: receipt names unplanned canonical inputs',
    );
  }
}

/// An owned preparation isolate whose result settles only after its exit.
class RuntimeArtworkPreparation {
  RuntimeArtworkPreparation({
    required RuntimeArtworkMap map,
    required List<dynamic> metadata,
    required Directory cache,
    required Directory stage,
    required int vectorFormat,
  }) {
    result = _run(map, metadata, cache.path, stage.path, vectorFormat);
  }

  /// The verified output or the failure observed before worker exit.
  late final Future<VerifiedRuntimeArtwork> result;
  Isolate? _isolate;
  bool _cancelled = false;

  /// Stops an unpublished candidate; await [result] before deleting its files.
  void cancel() {
    _cancelled = true;
    _isolate?.kill(priority: Isolate.immediate);
  }

  Future<VerifiedRuntimeArtwork> _run(
    RuntimeArtworkMap map,
    List<dynamic> metadata,
    String cache,
    String stage,
    int vectorFormat,
  ) async {
    final events = ReceivePort();
    try {
      _isolate = await Isolate.spawn(
        _prepareWorker,
        (events.sendPort, map, metadata, cache, stage, vectorFormat),
        onExit: events.sendPort,
        onError: events.sendPort,
        debugName: 'Prepare map ${map.id}',
      );
      if (_cancelled) _isolate!.kill(priority: Isolate.immediate);
      VerifiedRuntimeArtwork? verified;
      (Exception, String)? failure;
      await for (final event in events) {
        if (event == null) break;
        if (event is VerifiedRuntimeArtwork) verified = event;
        if (event is (Exception, String)) failure = event;
        if (event case [final String message, final String stack]) {
          failure = (FormatException(message), stack);
        }
      }
      if (_cancelled) {
        throw const FormatException('Artwork preparation stopped');
      }
      if (failure case (final error, final stack)) {
        Error.throwWithStackTrace(error, StackTrace.fromString(stack));
      }
      return verified ??
          (throw const FormatException(
            'Artwork preparation ended without an output',
          ));
    } finally {
      events.close();
      _isolate = null;
    }
  }
}

Future<void> _prepareWorker(
  (SendPort, RuntimeArtworkMap, List<dynamic>, String, String, int) request,
) async {
  final (reply, map, metadata, cache, stage, vectorFormat) = request;
  try {
    final verified = await prepareRuntimeArtwork(
      map: map,
      metadata: metadata,
      cache: Directory(cache),
      stage: Directory(stage),
      vectorFormat: vectorFormat,
    );
    Isolate.exit(reply, verified);
  } on Exception catch (error, stack) {
    Isolate.exit(reply, (error, stack.toString()));
  }
}

/// Reads an owned regular file without buffering more than [limit] bytes.
Future<Uint8List> readBoundedArtworkFile(
  File file, {
  required int limit,
}) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw FileSystemException(
      'Artwork file is missing or not a regular file',
      file.path,
    );
  }
  final handle = await file.open();
  try {
    final length = await handle.length();
    if (length > limit) {
      throw FormatException(
        'Artwork file exceeds its byte limit: ${file.path}',
      );
    }
    final bytes = await handle.read(length);
    if (bytes.length != length || await handle.readByte() != -1) {
      throw FileSystemException(
        'Artwork file changed during verification',
        file.path,
      );
    }
    return bytes;
  } finally {
    await handle.close();
  }
}
