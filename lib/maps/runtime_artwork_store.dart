import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'live_map_normalizer.dart' show canonicalJson;
import 'prepared_map.dart';
import 'runtime_artwork_plan.dart';
import 'runtime_artwork_prepare.dart';

const _receiptName = 'receipt.json';
final _generationName = RegExp(r'^\d{12}-[a-f0-9]{16}$');
final _digest = RegExp(r'^[a-f0-9]{64}$');
final _processWriters = <String>{};

/// Which verified artwork, if any, can be used for a map.
enum RuntimeArtworkAvailability { current, bundled, earlier, unavailable }

/// A resolved map source. Close the local [generation] when no longer used.
typedef RuntimeArtworkChoice = ({
  RuntimeArtworkAvailability availability,
  RuntimeArtworkGeneration? generation,
  bool rejectedLocal,
});

/// A retained local generation with a non-aliasing renderer asset namespace.
class RuntimeArtworkGeneration {
  RuntimeArtworkGeneration._(
    this.identity,
    this.directory,
    this.map,
    this.outputs,
    this._handle,
  );

  /// The immutable name allocated to this generation under the writer lock.
  final String identity;

  /// The published directory, never the temporary staging directory.
  final Directory directory;

  /// The validated scene and generation-local asset paths.
  final PreparedMap map;

  /// The full verified output inventory, including witnesses.
  final Map<String, String> outputs;

  final RandomAccessFile _handle;
  int _readers = 1;
  bool _closed = false;

  /// Holds the generation while current scene work may access its files.
  Future<void> Function() retain() {
    if (_readers == 0) throw StateError('Artwork generation is closed');
    _readers++;
    var released = false;
    return () async {
      if (released) return;
      released = true;
      await _release();
    };
  }

  /// Releases the caller's owning lease after any in-flight use has retained it.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _release();
  }

  Future<void> _release() async {
    if (--_readers == 0) await _handle.close();
  }

  /// Reads a release-authorized relative asset while retaining its file lease.
  Future<Uint8List> readAsset(String relative) async {
    final wanted = outputs[relative];
    if (wanted == null) {
      throw FormatException('Unknown local artwork asset $relative');
    }
    final release = retain();
    try {
      final bytes = await readBoundedArtworkFile(
        File('${directory.path}/$relative'),
        limit: runtimeArtworkControlLimit,
      );
      if (_hash(bytes) != wanted) {
        throw FormatException('Installed art changed: $relative');
      }
      return bytes;
    } finally {
      await release();
    }
  }
}

/// Profile-local map generations and their source cache.
class RuntimeArtworkStore {
  RuntimeArtworkStore(Directory profile, {this._rename = _renameGeneration})
    : _root = Directory('${profile.absolute.path}/map-art');

  final Directory _root;
  final Future<Directory> Function(Directory, String) _rename;
  Directory get _maps => Directory('${_root.path}/maps');
  Directory get _staging => Directory('${_root.path}/staging');
  Directory get _leases => Directory('${_root.path}/leases');

  /// The private cache directory, keyed by reviewed original SHA-256.
  Directory get cacheDirectory => Directory('${_root.path}/sources');

  /// Whether this profile has a local generation tree to resolve at startup.
  Future<bool> hasLocalArtwork() async =>
      await _directory(_root) && await _directory(_maps);

  /// Resolves one map under current-local, bundle, then verified-earlier precedence.
  Future<RuntimeArtworkChoice> resolve(
    RuntimeArtworkMap plan, {
    required bool bundled,
  }) async {
    var rejectedLocal = false;
    RuntimeArtworkChoice fallback() => (
      availability: bundled
          ? RuntimeArtworkAvailability.bundled
          : RuntimeArtworkAvailability.unavailable,
      generation: null,
      rejectedLocal: rejectedLocal,
    );
    if (!await hasLocalArtwork() || !await _directory(_leases)) {
      return fallback();
    }
    RuntimeArtworkGeneration? earlier;
    try {
      for (final (identity, directory) in await _published(plan.id)) {
        final lease = await _openLease(plan.id, identity, FileLock.shared);
        if (lease == null) continue;
        RuntimeArtworkGeneration? opened;
        try {
          final data = await _checkInIsolate(directory.path, plan, identity);
          opened = RuntimeArtworkGeneration._(
            identity,
            directory,
            data.map,
            Map.unmodifiable(data.outputs),
            lease,
          );
          if (data.current) {
            await earlier?.close();
            return (
              availability: RuntimeArtworkAvailability.current,
              generation: opened,
              rejectedLocal: rejectedLocal,
            );
          }
          if (!bundled && earlier == null) {
            earlier = opened;
          } else {
            await opened.close();
          }
        } on FormatException {
          rejectedLocal = true;
          if (opened == null) await lease.close();
        } on FileSystemException {
          rejectedLocal = true;
          if (opened == null) await lease.close();
        } on ArgumentError {
          rejectedLocal = true;
          if (opened == null) await lease.close();
        } on TypeError {
          rejectedLocal = true;
          if (opened == null) await lease.close();
        }
      }
      if (earlier != null) {
        return (
          availability: RuntimeArtworkAvailability.earlier,
          generation: earlier,
          rejectedLocal: rejectedLocal,
        );
      }
      return fallback();
    } on Object {
      await earlier?.close();
      rethrow;
    }
  }

  /// Tries to acquire this profile's only writer without waiting.
  Future<RuntimeArtworkWriter?> tryLockWriter() async {
    await _root.parent.create(recursive: true);
    await _ensureDirectory(_root);
    final key = await _root.resolveSymbolicLinks();
    if (!_processWriters.add(key)) return null;
    RandomAccessFile? handle;
    var transferred = false;
    try {
      handle = await _lock(
        File('${_root.path}/install.lock'),
        FileLock.exclusive,
        create: true,
      );
      if (handle == null) return null;
      for (final dir in [_maps, _staging, _leases, cacheDirectory]) {
        await _ensureDirectory(dir);
      }
      final writer = RuntimeArtworkWriter._(this, handle, key);
      transferred = true;
      return writer;
    } finally {
      if (!transferred) {
        _processWriters.remove(key);
        await handle?.close();
      }
    }
  }

  Future<List<(String, Directory)>> _published(String mapId) async {
    final parent = Directory('${_maps.path}/$mapId');
    if (!await _directory(parent)) return [];
    final generations = <(String, Directory)>[];
    await for (final entry in parent.list(followLinks: false)) {
      final name = _basename(entry.path);
      if (entry is! Directory ||
          !_generationName.hasMatch(name) ||
          generations.length >= 3) {
        throw FileSystemException('Unexpected generation entry', entry.path);
      }
      generations.add((name, entry));
    }
    return generations..sort((a, b) => b.$1.compareTo(a.$1));
  }

  Future<RandomAccessFile?> _openLease(
    String mapId,
    String name,
    FileLock mode, {
    bool create = false,
  }) async {
    final parent = Directory('${_leases.path}/$mapId');
    if (create) {
      await _ensureDirectory(parent);
    } else if (!await _directory(parent)) {
      return null;
    }
    return _lock(File('${parent.path}/$name.lock'), mode, create: create);
  }

  /// Whether the player has already answered the first-run artwork prompt.
  Future<bool> promptSeen() async =>
      await _directory(_root) &&
      await FileSystemEntity.type(
            '${_root.path}/prompt-seen',
            followLinks: false,
          ) ==
          FileSystemEntityType.file;

  /// Remembers first-run consent or postponement without starting installation.
  Future<void> rememberPrompt() async {
    await _root.parent.create(recursive: true);
    await _ensureDirectory(_root);
    final marker = File('${_root.path}/prompt-seen');
    if (await promptSeen()) return;
    final scratch = await _root.createTemp('prompt-');
    try {
      final ready = await File('${scratch.path}/seen')
          .writeAsString('1\n', flush: true);
      if (!await promptSeen()) await ready.rename(marker.path);
    } finally {
      await scratch.delete(recursive: true);
    }
  }
}

/// A writer that owns the profile's OS lock and all staging mutations.
class RuntimeArtworkWriter {
  RuntimeArtworkWriter._(this._store, this._handle, this._key);
  final RuntimeArtworkStore _store;
  final RandomAccessFile _handle;
  final String _key;
  final _usage = <String, List<(String, int)>>{};
  final _blockedPrunes = <String>{};
  int _cachedBytes = 0;
  bool _closed = false;
  FileSystemException? _pruneFailure;

  /// Releases the profile lock after all admitted work has settled.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _handle.close();
    } finally {
      _processWriters.remove(_key);
    }
  }

  /// Removes unpublished scratch and counts retained sources and generations.
  Future<void> prepare(RuntimeArtworkPlan plan) async {
    await for (final entry in _store._staging.list(followLinks: false)) {
      if (entry is! Directory || !_basename(entry.path).startsWith('work-')) {
        throw FileSystemException(
          'Unexpected artwork staging entry',
          entry.path,
        );
      }
      await entry.delete(recursive: true);
    }
    await for (final entry in _store.cacheDirectory.list(followLinks: false)) {
      if (entry is! File) {
        throw FileSystemException('Unexpected source cache entry', entry.path);
      }
      final length = await entry.length();
      if (length > runtimeArtworkBodyLimit ||
          !plan.sourcesByHash.containsKey(_basename(entry.path))) {
        await entry.delete();
      } else {
        _cachedBytes += length;
      }
    }
    if (_cachedBytes > runtimeArtworkRunLimit) {
      throw FileSystemException(
        'Artwork source cache is over its limit',
        _store.cacheDirectory.path,
      );
    }
    for (final id in plan.maps.keys) {
      final existing = await _store._published(id);
      if (existing.length > 2) {
        if (await _pruneOldest(id, existing.last)) {
          existing.removeLast();
        } else {
          _blockedPrunes.add(id);
        }
      }
      _usage[id] = [
        for (final (name, dir) in existing) (name, await _treeBytes(dir)),
      ];
    }
  }

  /// Refuses only this map when a leftover generation still has a reader.
  void checkRetention(String mapId) {
    if (_blockedPrunes.contains(mapId)) {
      throw RuntimeArtworkRetentionFailure(mapId);
    }
  }

  File _source(RuntimeArtworkSource source) =>
      File('${_store.cacheDirectory.path}/${source.sha256}');

  /// Rehashes cache bytes before admitting this source without HTTP.
  Future<bool> contains(RuntimeArtworkSource source) async {
    final file = _source(source);
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file) {
      throw FileSystemException('Unsafe artwork source cache', file.path);
    }
    final length = await file.length();
    if (length <= runtimeArtworkBodyLimit) {
      final digest = await _fileDigest(file, runtimeArtworkBodyLimit);
      final png = source.png;
      if (digest == source.sha256 ||
          (png != null && length == png.length && digest == png.fileSha256)) {
        return true;
      }
    }
    await file.delete();
    _cachedBytes -= length;
    return false;
  }

  /// Publishes an already-admitted source by atomically replacing its temp file.
  Future<void> save(RuntimeArtworkSource source, Uint8List bytes) async {
    final path = _source(source);
    final tmp = File('${path.path}.tmp');
    if (_cachedBytes + bytes.length > runtimeArtworkRunLimit) {
      throw FileSystemException(
        'Artwork source cache limit reached',
        path.path,
      );
    }
    _cachedBytes += bytes.length;
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(path.path);
    } on FileSystemException {
      _cachedBytes -= bytes.length;
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
  }

  /// Creates private staging on the publication volume.
  Future<Directory> stage() => _store._staging.createTemp('work-');

  /// Publishes a complete map by directory rename, then safely prunes its oldest version.
  Future<void> publish(
    Directory stage,
    RuntimeArtworkMap map,
    VerifiedRuntimeArtwork artwork, {
    required String release,
  }) async {
    if (_pruneFailure case final failed?) throw failed;
    checkRetention(map.id);
    final existing = await _store._published(map.id);
    final history = _usage[map.id]!;
    final next = existing.isEmpty
        ? 1
        : int.parse(existing.first.$1.split('-').first) + 1;
    final identity =
        '${next.toString().padLeft(12, '0')}-${_hash(utf8.encode(stage.path)).substring(0, 16)}';
    final destination = Directory('${_store._maps.path}/${map.id}/$identity');
    final receipt = await _receiptFor(map.record, artwork, identity, release);
    await File('${stage.path}/$_receiptName')
        .writeAsBytes(receipt, flush: true);
    final size = await _treeBytes(stage);
    var current = size;
    var predecessor = history.isEmpty ? 0 : history.first.$2;
    for (final entry in _usage.entries) {
      if (entry.key == map.id) continue;
      if (entry.value.isNotEmpty) current += entry.value.first.$2;
      for (final (_, bytes) in entry.value.skip(1)) {
        predecessor += bytes;
      }
    }
    if (current > runtimeArtworkRunLimit ||
        predecessor > runtimeArtworkRunLimit) {
      throw FileSystemException(
        'Installed artwork generation limit reached',
        destination.path,
      );
    }
    final victim = existing.length == 2 ? existing.last : null;
    final prune = victim == null
        ? null
        : await _store._openLease(map.id, victim.$1, FileLock.exclusive);
    if (victim != null && prune == null) {
      throw RuntimeArtworkRetentionFailure(map.id);
    }
    try {
      await _ensureDirectory(destination.parent);
      if (await FileSystemEntity.type(destination.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw FileSystemException(
          'Artwork generation identity collision',
          destination.path,
        );
      }
      final newLease = await _store._openLease(
        map.id,
        identity,
        FileLock.exclusive,
        create: true,
      );
      if (newLease == null) {
        throw FileSystemException(
          'Cannot initialize a generation lease',
          destination.path,
        );
      }
      await newLease.close();
      try {
        await _store._rename(stage, destination.path);
      } on FileSystemException {
        if (!await destination.exists()) await _deleteLease(map.id, identity);
        rethrow;
      }
      _usage[map.id] = [
        (identity, size),
        if (history.isNotEmpty) history.first,
      ];
      if (victim != null) {
        try {
          await victim.$2.delete(recursive: true);
        } on FileSystemException catch (error) {
          _pruneFailure = error;
        }
      }
    } finally {
      await prune?.close();
    }
    if (victim != null && _pruneFailure == null) {
      await _deleteLease(map.id, victim.$1);
    }
  }

  Future<bool> _pruneOldest(String id, (String, Directory) oldest) async {
    final lock = await _store._openLease(id, oldest.$1, FileLock.exclusive);
    if (lock == null) return false;
    try {
      await oldest.$2.delete(recursive: true);
    } finally {
      await lock.close();
    }
    await _deleteLease(id, oldest.$1);
    return true;
  }

  Future<void> _deleteLease(String map, String token) async {
    final lease = File('${_store._leases.path}/$map/$token.lock');
    try {
      await lease.delete();
    } on FileSystemException catch (error) {
      _pruneFailure = error;
    }
  }
}

/// A new map cannot replace the oldest of two versions while it is leased.
final class RuntimeArtworkRetentionFailure implements Exception {
  const RuntimeArtworkRetentionFailure(this.mapId);

  /// The affected map; other maps can still finish.
  final String mapId;

  @override
  String toString() =>
      'An earlier version of $mapId is in use in another window.';
}

Future<RandomAccessFile?> _lock(
  File file,
  FileLock mode, {
  required bool create,
}) async {
  final type = await FileSystemEntity.type(file.path, followLinks: false);
  if (!create && type == FileSystemEntityType.notFound) return null;
  if (type != FileSystemEntityType.file &&
      type != FileSystemEntityType.notFound) {
    throw FileSystemException('Unsafe artwork lock path', file.path);
  }
  final handle = await file.open(
    mode: create ? FileMode.append : FileMode.read,
  );
  try {
    await handle.lock(mode);
    return handle;
  } on FileSystemException catch (error) {
    await handle.close();
    final code = error.osError?.errorCode;
    if (Platform.isWindows ? code == 33 : code == 11 || code == 13) return null;
    rethrow;
  }
}

Future<bool> _directory(Directory dir) async {
  final type = await FileSystemEntity.type(dir.path, followLinks: false);
  if (type == FileSystemEntityType.notFound) return false;
  if (type != FileSystemEntityType.directory) {
    throw FileSystemException('Unsafe artwork directory', dir.path);
  }
  return true;
}

Future<void> _ensureDirectory(Directory dir) async {
  if (!await _directory(dir)) await dir.create();
}

String _basename(String path) => path.replaceAll('\\', '/').split('/').last;
String _hash(List<int> bytes) => sha256.convert(bytes).toString();

Future<String> _fileDigest(File file, int maximum) async {
  var length = 0;
  final chunks = file.openRead().map((chunk) {
    length += chunk.length;
    if (length > maximum) {
      throw FormatException(
        'Artwork file is over its size limit: ${file.path}',
      );
    }
    return chunk;
  });
  return (await sha256.bind(chunks).first).toString();
}

Future<int> _treeBytes(Directory root) async {
  var size = 0;
  var entries = 0;
  await for (final entry in root.list(recursive: true, followLinks: false)) {
    if (++entries > 32768 || entry is Link) {
      throw FileSystemException('Unsafe artwork tree', entry.path);
    }
    if (entry is File) size += await entry.length();
    if (size > runtimeArtworkRunLimit) {
      throw FileSystemException(
        'Artwork tree exceeds its size limit',
        root.path,
      );
    }
  }
  return size;
}

Future<Uint8List> _receiptFor(
  Map<String, dynamic> record,
  VerifiedRuntimeArtwork art,
  String identity,
  String release,
) => Isolate.run(() {
  final payload = {
    'schemaVersion': 1,
    'preparationVersion': preparedPackVersion,
    'vectorFormat': preparedVectorCodecFormat,
    'identity': identity,
    'release': release,
    'record': record,
    'outputs': art.outputs,
    'canonicalSources': art.canonicalSources,
  };
  return utf8.encode(
    jsonEncode({
      'payload': payload,
      'sha256': _hash(utf8.encode(canonicalJson(payload))),
    }),
  );
});

Future<({PreparedMap map, bool current, Map<String, String> outputs})>
_checkInIsolate(String path, RuntimeArtworkMap plan, String identity) =>
    Isolate.run(() => _checkGeneration(path, plan, identity));

Future<({PreparedMap map, bool current, Map<String, String> outputs})>
_checkGeneration(String path, RuntimeArtworkMap plan, String identity) async {
  final dir = Directory(path);
  if (!await _directory(dir)) {
    throw const FormatException('Artwork generation is absent');
  }
  final receipt = jsonDecode(
    utf8.decode(
      await readBoundedArtworkFile(
        File('$path/$_receiptName'),
        limit: runtimeArtworkControlLimit,
      ),
    ),
  );
  if (receipt case {
    'payload': final Map<String, dynamic> payload,
    'sha256': final String seal,
  }) {
    if (_hash(utf8.encode(canonicalJson(payload))) != seal ||
        payload['identity'] != identity ||
        payload['schemaVersion'] != 1 ||
        payload['preparationVersion'] != preparedPackVersion ||
        payload['vectorFormat'] != preparedVectorCodecFormat) {
      throw const FormatException('Artwork generation receipt mismatch');
    }
    final record = payload['record'];
    final rawOutputs = payload['outputs'];
    final rawCanonical = payload['canonicalSources'];
    if (record is! Map<String, dynamic> ||
        record['id'] != plan.id ||
        rawOutputs is! Map<String, dynamic> ||
        rawOutputs.isEmpty ||
        rawOutputs.length > 16384 ||
        rawCanonical is! Map<String, dynamic>) {
      throw const FormatException('Incomplete artwork generation receipt');
    }
    final outputs = _hashes(rawOutputs);
    final canonicalSources = _hashes(rawCanonical);
    final root = path.replaceAll('\\', '/');
    final seen = <String>{};
    var bytes = 0;
    await for (final entry in dir.list(recursive: true, followLinks: false)) {
      if (entry is Directory) continue;
      final relative = entry.path
          .replaceAll('\\', '/')
          .substring(root.length + 1);
      if (entry is! File) {
        throw const FormatException('Unexpected artwork link');
      }
      if (relative == _receiptName) continue;
      final wanted = outputs[relative];
      if (wanted == null ||
          !seen.add(relative) ||
          !_outputPath(relative, plan.id)) {
        throw FormatException('Unexpected output $relative');
      }
      final size = await entry.length();
      bytes += size;
      if (bytes > runtimeArtworkRunLimit ||
          await _fileDigest(entry, runtimeArtworkControlLimit) != wanted) {
        throw FormatException('Installed artwork does not match $relative');
      }
    }
    if (seen.length != outputs.length) {
      throw const FormatException('Missing installed artwork');
    }
    final assetRoot = '$localArtworkAssetPrefix${plan.id}/$identity/';
    final map = PreparedMap.fromJson(record, assetRoot: assetRoot);
    for (final relative in [
      for (final component in map.components) component.path,
      for (final tile in map.tiles) tile.path,
      for (final dependency in map.rasterDependencies) ...dependency.assetPaths,
    ]) {
      if (!outputs.containsKey(relative.substring(assetRoot.length))) {
        throw const FormatException(
          'Installed scene escapes its verified artwork',
        );
      }
    }
    _verifyRasterRepresentation(record, outputs, canonicalSources);
    var current = true;
    try {
      verifyRuntimeArtworkCandidate(
        plan,
        scene: record,
        outputs: outputs,
        canonicalSources: canonicalSources,
        vectorFormat: preparedVectorCodecFormat,
      );
    } on FormatException {
      current = false;
    }
    return (map: map, current: current, outputs: outputs);
  }
  throw const FormatException('Invalid artwork receipt');
}

bool _outputPath(String path, String id) =>
    path.startsWith('artwork/$id/') ||
    path.startsWith('artwork/dependencies/$id/') ||
    RegExp(r'^evidence/tile-alpha/[a-f0-9]{64}\.png$').hasMatch(path);

Map<String, String> _hashes(Map<String, dynamic> input) => {
  for (final e in input.entries)
    e.key: e.value is String && _digest.hasMatch(e.value as String)
        ? e.value as String
        : (throw const FormatException('Invalid artwork receipt hash')),
};

void _verifyRasterRepresentation(
  Map<String, dynamic> scene,
  Map<String, String> outputs,
  Map<String, String> canonicalSources,
) {
  final variants = <String>{};
  for (final group in [
    ...scene['floors'] as List,
    ...?scene['rasterDependencies'] as List?,
  ]) {
    if (group case {'artwork': {'tiles': final List tiles}}) {
      for (final row in tiles) {
        if (row case {
          'sourceSha256': final String hash,
          'empty': final bool empty,
        }) {
          final canonical = canonicalSources[hash];
          if (canonical != null) variants.add(hash);
          final output = empty ? 'evidence/tile-alpha/$hash.png' : row['path'];
          if (outputs[output] != (canonical ?? hash)) {
            throw const FormatException(
              'Installed raster representation mismatch',
            );
          }
        } else {
          throw const FormatException('Invalid raster source identity');
        }
      }
    }
  }
  if (variants.length != canonicalSources.length) {
    throw const FormatException('Unused canonical raster representation');
  }
}

Future<Directory> _renameGeneration(Directory stage, String destination) =>
    stage.rename(destination);
