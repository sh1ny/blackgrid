import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../data/conditional_download.dart';
import 'runtime_artwork_plan.dart';
import 'runtime_artwork_png.dart';

/// Refusal of an artwork source, with an explanation safe to show in Settings.
class RuntimeArtworkDownloadFailure implements Exception {
  const RuntimeArtworkDownloadFailure(this.message);

  /// Why an artwork request could not produce a verified source.
  final String message;

  @override
  String toString() => message;
}

/// The downloaded pixels match but their canonical encoding has drifted.
final class RuntimeArtworkCanonicalMismatch
    extends RuntimeArtworkDownloadFailure {
  RuntimeArtworkCanonicalMismatch(this.path, this.original)
    : super('$path: canonical file differs from its release pin.');

  /// The logical name of the affected source.
  final String path;

  /// The reviewed original file identity.
  final String original;
}

/// An installation-wide stop, rather than a failure isolated to one map.
final class RuntimeArtworkDownloadStopped
    extends RuntimeArtworkDownloadFailure {
  const RuntimeArtworkDownloadStopped(super.message);
}

/// One explicitly requested install run's bounded network admission.
class RuntimeArtworkDownloader {
  RuntimeArtworkDownloader(
    this._client, {
    this._bodyLimit = runtimeArtworkBodyLimit,
    int runLimit = runtimeArtworkRunLimit,
    this._timeout = const Duration(seconds: 30),
  }) : _bytesRemaining = runLimit;

  final http.Client _client;
  final int _bodyLimit;
  final Duration _timeout;
  final _abort = StreamController<void>.broadcast(sync: true);
  final _failures = <String, Exception>{};
  RuntimeArtworkDownloadStopped? _stopped;
  int _bytesRemaining;

  /// Cancels started requests and prevents any further transfer in this run.
  void cancel() =>
      _stop(const RuntimeArtworkDownloadStopped('Artwork download stopped.'));

  void _stop(RuntimeArtworkDownloadStopped reason) {
    if (_stopped != null) return;
    _stopped = reason;
    _abort.add(null);
    unawaited(_abort.close());
  }

  /// Verifies and saves missing [sources], with at most four requests active.
  ///
  /// [cached] must return true only for checked files. The caller passes the
  /// plan's chosen carrier for each hash and runs one map batch at a time.
  /// [save] receives only an exact original file or a verified canonical PNG.
  /// After failure, admitted requests settle before the batch returns.
  Future<void> acquire(
    Iterable<RuntimeArtworkSource> sources, {
    required Future<bool> Function(RuntimeArtworkSource) cached,
    required Future<void> Function(RuntimeArtworkSource, Uint8List) save,
    void Function()? onDownloading,
  }) async {
    _checkStopped();
    final pending = {for (final source in sources) source.sha256: source}
        .values
        .iterator;
    (Exception, StackTrace)? failure;
    var notified = false;

    Future<void> worker() async {
      while (failure == null && _stopped == null && pending.moveNext()) {
        final source = pending.current;
        try {
          if (await cached(source)) continue;
          if (failure != null || _stopped != null) return;
          if (_failures[source.sha256] case final previous?) throw previous;
          if (!notified) {
            notified = true;
            onDownloading?.call();
          }
          final Uint8List bytes;
          try {
            bytes = await _fetch(source);
          } on Exception catch (error) {
            if (_stopped == null) _failures[source.sha256] = error;
            rethrow;
          }
          _checkStopped();
          await save(source, bytes);
        } on Exception catch (error, stack) {
          failure ??= (error, stack);
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    _checkStopped();
    if (failure case (final error, final stack)) {
      Error.throwWithStackTrace(error, stack);
    }
  }

  void _charge(int length) {
    _checkStopped();
    if (length > _bytesRemaining) {
      const failure = RuntimeArtworkDownloadStopped(
        'Artwork installation limit reached.',
      );
      _stop(failure);
      throw failure;
    }
    _bytesRemaining -= length;
  }

  void _checkStopped() {
    if (_stopped case final reason?) throw reason;
  }

  Future<Uint8List> _fetch(RuntimeArtworkSource source) async {
    final png = source.png;
    final ConditionalDownloadResult result;
    try {
      result = await fetchConditionalBytes(
        _client,
        source.uri,
        maxBytes: _bodyLimit,
        timeout: _timeout,
        accept: png == null ? 'image/svg+xml' : 'image/png',
        acceptEncoding: 'identity',
        userAgent: 'Targrid/1',
        abortSignal: _abort.stream,
        onChunk: _charge,
      );
    } on DownloadTooLarge {
      throw RuntimeArtworkDownloadFailure(
        '${source.path}: artwork response limit reached.',
      );
    } on DownloadHttpFailure catch (error) {
      throw RuntimeArtworkDownloadFailure(
        '${source.path}: HTTP ${error.statusCode}.',
      );
    }
    final bytes = (result as DownloadedBody).response.bodyBytes;
    if (sha256.convert(bytes).toString() == source.sha256) return bytes;
    if (png == null) {
      throw RuntimeArtworkDownloadFailure(
        '${source.path}: artwork hash did not match.',
      );
    }
    try {
      return await _canonical(bytes, png);
    } on RuntimeCanonicalPngMismatch {
      throw RuntimeArtworkCanonicalMismatch(source.path, source.sha256);
    } on FormatException catch (error) {
      throw RuntimeArtworkDownloadFailure('${source.path}: ${error.message}.');
    }
  }
}

Future<Uint8List> _canonical(Uint8List bytes, RuntimePngPin pin) =>
    Isolate.run(() => canonicalizeRuntimePng(bytes, pin));
