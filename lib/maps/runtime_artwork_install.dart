import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'runtime_artwork_download.dart';
import 'runtime_artwork_plan.dart';
import 'runtime_artwork_prepare.dart';
import 'runtime_artwork_store.dart';

/// The current stage of one map's explicit installation.
enum RuntimeArtworkStage { queued, downloading, preparing, ready, failed }

/// A playback-independent progress update for one supported map.
typedef RuntimeArtworkProgress = ({
  String mapId,
  RuntimeArtworkStage stage,
  String? message,
});

/// Whether a requested install settled, found a competing writer, or stopped.
enum RuntimeArtworkRun { complete, busy, stopped }

/// Installs release-pinned artwork independently of the app shell.
class RuntimeArtworkInstaller {
  RuntimeArtworkInstaller(
    this._store,
    this._client, {
    this.runDeadline = const Duration(minutes: 20),
  });

  final RuntimeArtworkStore _store;
  final http.Client _client;

  /// A run-wide hang guard, independent of the individual request timeout.
  final Duration runDeadline;

  Future<RuntimeArtworkRun>? _active;
  RuntimeArtworkDownloader? _download;
  RuntimeArtworkPreparation? _worker;
  bool _cancelled = false;
  String? _lastError;

  /// The message for the last run-wide refusal, if any.
  String? get lastError => _lastError;

  /// Installs missing current maps and leaves earlier verified files untouched.
  ///
  /// [onReady] observes a finished, already visible commit or a verified current
  /// map installed by another run. A repeated action shares the in-flight run.
  Future<RuntimeArtworkRun> install(
    RuntimeArtworkPlan plan, {
    void Function(RuntimeArtworkProgress)? onProgress,
    FutureOr<void> Function(String mapId)? onReady,
  }) {
    if (_active case final current?) return current;
    _cancelled = false;
    _lastError = null;
    return _active = _run(plan, onProgress, onReady).whenComplete(() {
      _active = null;
    });
  }

  /// Stops transfers and preparation, letting an already-started commit finish.
  void cancel() => _stop('Artwork installation stopped.');

  void _stop(String reason) {
    _lastError ??= reason;
    _cancelled = true;
    _download?.cancel();
    _worker?.cancel();
  }

  void _checkActive() {
    if (_cancelled) throw RuntimeArtworkDownloadStopped(_lastError!);
  }

  Future<RuntimeArtworkRun> _run(
    RuntimeArtworkPlan plan,
    void Function(RuntimeArtworkProgress)? progress,
    FutureOr<void> Function(String)? ready,
  ) async {
    final deadline = Timer(
      runDeadline,
      () => _stop('Artwork installation timed out.'),
    );
    RuntimeArtworkWriter? writer;
    void stage(
      RuntimeArtworkMap map,
      RuntimeArtworkStage value, [
      String? message,
    ]) => progress?.call((mapId: map.id, stage: value, message: message));
    try {
      writer = await _store.tryLockWriter();
      if (writer == null) return RuntimeArtworkRun.busy;
      _checkActive();
      final pending = <RuntimeArtworkMap>[];
      for (final map in plan.maps.values) {
        final existing = await _store.resolve(map, bundled: true);
        await existing.generation?.close();
        _checkActive();
        if (existing.availability == RuntimeArtworkAvailability.current) {
          await ready?.call(map.id);
          stage(map, RuntimeArtworkStage.ready);
        } else {
          stage(map, RuntimeArtworkStage.queued);
          pending.add(map);
        }
      }
      if (pending.isEmpty) return RuntimeArtworkRun.complete;
      await writer.prepare(plan);
      final downloader = _download = RuntimeArtworkDownloader(_client);
      for (final map in pending) {
        _checkActive();
        try {
          writer.checkRetention(map.id);
          await downloader.acquire(
            map.sources.values.map(
              (source) => plan.sourcesByHash[source.sha256]!,
            ),
            cached: writer.contains,
            save: writer.save,
            onDownloading: () => stage(map, RuntimeArtworkStage.downloading),
          );
          _checkActive();
          stage(map, RuntimeArtworkStage.preparing);
          final temporary = await writer.stage();
          try {
            _checkActive();
            final worker = _worker = RuntimeArtworkPreparation(
              map: map,
              metadata: plan.metadata,
              cache: _store.cacheDirectory,
              stage: temporary,
              vectorFormat: plan.vectorFormat,
            );
            final verified = await worker.result;
            _worker = null;
            _checkActive();
            await writer.publish(
              temporary,
              map,
              verified,
              release: plan.version,
            );
          } finally {
            _worker = null;
            if (await temporary.exists()) {
              await temporary.delete(recursive: true);
            }
          }
        } on RuntimeArtworkDownloadStopped {
          rethrow;
        } on FileSystemException {
          rethrow;
        } on Exception catch (error) {
          _checkActive();
          stage(map, RuntimeArtworkStage.failed, error.toString());
          continue;
        }
        await ready?.call(map.id);
        stage(map, RuntimeArtworkStage.ready);
      }
      return _cancelled
          ? RuntimeArtworkRun.stopped
          : RuntimeArtworkRun.complete;
    } on RuntimeArtworkDownloadStopped catch (error) {
      _lastError ??= error.message;
      return RuntimeArtworkRun.stopped;
    } on FileSystemException catch (error) {
      _lastError ??= 'Could not use map storage: ${error.message}.';
      return RuntimeArtworkRun.stopped;
    } finally {
      deadline.cancel();
      _download = null;
      await writer?.close();
    }
  }
}
