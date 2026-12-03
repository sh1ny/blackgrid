import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'runtime_artwork_plan.dart';

/// The verified cache bytes and the hash of their actual representation.
typedef CheckedArtworkSource = ({Uint8List bytes, String sha256});

/// A cache of approved source representations, keyed by original SHA-256.
///
/// Only the owner of the cache writer lock calls [prepare], [contains] or
/// [save]. Readers recheck bytes even if a writer already checked the cache.
class RuntimeArtworkCache {
  RuntimeArtworkCache(this.directory);

  /// The directory containing only hash-named source files.
  final Directory directory;
  int _cachedBytes = 0;

  File _file(RuntimeArtworkSource source) =>
      File('${directory.path}/${source.sha256}');

  /// Removes stale files and counts the retained source set under the lock.
  Future<void> prepare(Set<String> retain) async {
    final type = await FileSystemEntity.type(
      directory.path,
      followLinks: false,
    );
    if (type == FileSystemEntityType.notFound) {
      await directory.create(recursive: true);
    } else if (type != FileSystemEntityType.directory) {
      throw FileSystemException('Unsafe artwork source cache', directory.path);
    }
    var size = 0;
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File) {
        throw FileSystemException('Unexpected source cache entry', entry.path);
      }
      final length = await entry.length();
      final name = entry.uri.pathSegments.last;
      if (length > runtimeArtworkBodyLimit || !retain.contains(name)) {
        await entry.delete();
      } else {
        size += length;
      }
    }
    if (size > runtimeArtworkRunLimit) {
      throw FileSystemException(
        'Artwork source cache is over its limit',
        directory.path,
      );
    }
    _cachedBytes = size;
  }

  /// Rehashes a cache entry before accepting it without HTTP.
  Future<bool> contains(RuntimeArtworkSource source) async {
    final file = _file(source);
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file) {
      throw FileSystemException('Unsafe artwork source cache', file.path);
    }
    final length = await file.length();
    if (length <= runtimeArtworkBodyLimit &&
        _approved(
          source,
          await artworkFileDigest(file, runtimeArtworkBodyLimit),
          length,
        )) {
      return true;
    }
    await file.delete();
    _cachedBytes -= length;
    return false;
  }

  /// Stores bytes already admitted by the bounded downloader.
  Future<void> save(RuntimeArtworkSource source, Uint8List bytes) async {
    final file = _file(source);
    final tmp = File('${file.path}.tmp');
    if (_cachedBytes + bytes.length > runtimeArtworkRunLimit) {
      throw FileSystemException(
        'Artwork source cache limit reached',
        file.path,
      );
    }
    _cachedBytes += bytes.length;
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
    } on FileSystemException {
      _cachedBytes -= bytes.length;
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
  }

  /// Returns only bytes that still match an authorized cache representation.
  Future<CheckedArtworkSource> read(RuntimeArtworkSource source) async {
    final bytes = await readBoundedArtworkFile(
      _file(source),
      limit: runtimeArtworkBodyLimit,
    );
    final hash = sha256.convert(bytes).toString();
    if (!_approved(source, hash, bytes.length)) {
      throw FormatException(
        'Cached artwork hash did not match: ${source.path}',
      );
    }
    return (bytes: bytes, sha256: hash);
  }
}

bool _approved(RuntimeArtworkSource source, String digest, int length) {
  final png = source.png;
  return digest == source.sha256 ||
      (png != null && length == png.length && digest == png.fileSha256);
}

/// Hashes a regular file stream without admitting more than [maximum] bytes.
Future<String> artworkFileDigest(File file, int maximum) async {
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
