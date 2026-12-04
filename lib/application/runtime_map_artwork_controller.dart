import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../maps/prepared_map.dart';
import '../maps/runtime_artwork_install.dart';
import '../maps/runtime_artwork_plan.dart';
import '../maps/runtime_artwork_store.dart';
import 'map_controller.dart';

/// Coordinates explicit installation, usable map sources and file leases.
class RuntimeMapArtworkController extends ChangeNotifier {
  RuntimeMapArtworkController({
    required this._store,
    required this._installer,
    required this._maps,
    Future<RuntimeArtworkPlan> Function()? loadPlan,
  }) : _loadPlan = loadPlan ?? _loadReleasePlan {
    _maps.addListener(_reapRetiredSources);
  }

  final RuntimeArtworkStore _store;
  final RuntimeArtworkInstaller _installer;
  final MapController _maps;
  final Future<RuntimeArtworkPlan> Function() _loadPlan;
  final _generations = <String, RuntimeArtworkGeneration>{};
  final _wanted = <String, String>{};
  final _availability = <String, RuntimeArtworkAvailability>{};
  final _rejectedLocal = <String>{};
  final _progress = <String, RuntimeArtworkProgress>{};
  final _released = <Future<void>>{};
  Future<RuntimeArtworkPlan>? _plan;
  Future<void>? _opening;
  Future<void>? _running;
  String? _message;
  bool _checkingSaved = false;
  bool _installStopped = false;
  int _observedArtwork = 0;
  bool _offeredPrompt = false;
  bool _closed = false;

  /// Whether an explicit install action is currently running.
  bool get installing => _running != null;

  /// Whether an explicit install failed and its action should offer retry.
  bool get canRetry =>
      _installStopped ||
      _progress.values.any(
        (progress) => progress.stage == RuntimeArtworkStage.failed,
      );

  /// An install-wide refusal or profile preference write failure.
  String? get message => _message;

  /// The independent operation state for the requested map.
  RuntimeArtworkProgress? progressFor(String mapId) => _progress[mapId];

  /// The artwork the player can use while a map is prepared.
  RuntimeArtworkAvailability availabilityFor(String mapId) =>
      _availability[mapId] ?? RuntimeArtworkAvailability.unavailable;

  /// Whether startup is still checking the saved artwork for this map.
  bool checkingSaved(String mapId) =>
      _checkingSaved && !_availability.containsKey(mapId);

  /// Whether a published file generation failed verification for this map.
  bool rejectedLocal(String mapId) => _rejectedLocal.contains(mapId);

  /// Resolves published local maps without requesting any artwork.
  Future<void> open() => _opening ??= _open();

  Future<void> _open() async {
    if (_closed || _maps.pack == null) return;
    _checkingSaved = true;
    _notify();
    try {
      if (!await _store.hasLocalArtwork()) return;
      final plan = await _releasePlan();
      for (final id in plan.maps.keys) {
        if (_closed) return;
        await _resolve(plan, id);
      }
    } on Exception {
      _message = 'Saved map artwork could not be opened.';
    } finally {
      _checkingSaved = false;
      _notify();
    }
  }

  Future<RuntimeArtworkPlan> _releasePlan() => _plan ??= _loadPlan();

  /// Returns true once when this profile has no saved prompt response.
  Future<bool> shouldOfferDownload() async {
    if (_offeredPrompt || _closed) return false;
    _offeredPrompt = true;
    try {
      return !await _store.promptSeen() && !_closed;
    } on Exception {
      _message = 'Could not read the map download choice.';
      _notify();
      return false;
    }
  }

  /// Saves the prompt response; postponement never starts network work.
  Future<bool> rememberPrompt() async {
    if (_closed) return false;
    try {
      await _store.rememberPrompt();
      return !_closed;
    } on Exception {
      _message = 'Could not save your map download choice.';
      _notify();
      return false;
    }
  }

  /// Starts or joins the current explicit artwork install.
  Future<void> install() {
    if (_closed) return Future.value();
    if (_running case final work?) return work;
    final pending = _install().whenComplete(() {
      _running = null;
      _notify();
    });
    _running = pending;
    _notify();
    return pending;
  }

  Future<void> _install() async {
    _message = null;
    _installStopped = false;
    _progress.clear();
    try {
      await open();
      if (_closed) return;
      final plan = await _releasePlan();
      if (_closed) return;
      final run = await _installer.install(
        plan,
        onProgress: (progress) {
          if (progress.stage == RuntimeArtworkStage.ready &&
              _progress[progress.mapId]?.stage == RuntimeArtworkStage.failed) {
            return;
          }
          _progress[progress.mapId] = progress;
          _notify();
        },
        onReady: (id) => _resolve(plan, id, expectCurrent: true),
      );
      _installStopped = run == RuntimeArtworkRun.stopped;
      _message = switch (run) {
        RuntimeArtworkRun.complete => null,
        RuntimeArtworkRun.busy => 'Another Targrid window is downloading maps. When it finishes, use Download maps again or restart Targrid to use them.',
        RuntimeArtworkRun.stopped =>
          _installer.lastError ?? 'Artwork installation stopped.',
      };
      _progress.removeWhere(
        (_, progress) =>
            progress.stage != RuntimeArtworkStage.ready &&
            progress.stage != RuntimeArtworkStage.failed,
      );
    } on Exception {
      _installStopped = true;
      _message = 'Map artwork could not be installed.';
    }
  }

  Future<void> _resolve(
    RuntimeArtworkPlan plan,
    String id, {
    bool expectCurrent = false,
  }) async {
    if (_closed) return;
    final choice = await _store.resolve(plan.maps[id]!);
    final generation = choice.generation;
    if (_closed) {
      await generation?.close();
      return;
    }
    if (choice.rejectedLocal) {
      _rejectedLocal.add(id);
    } else {
      _rejectedLocal.remove(id);
    }
    PreparedMap? candidate;
    if (generation == null) {
      _wanted.remove(id);
    } else {
      final key = '$id/${generation.identity}';
      final source = _generations.putIfAbsent(key, () => generation);
      if (!identical(source, generation)) await generation.close();
      _wanted[id] = key;
      candidate = source.map;
    }
    final bound = candidate == null || await _maps.replaceArtwork(candidate);
    if (_closed) return;
    if (bound) {
      _availability[id] = choice.availability;
    } else {
      _wanted.remove(id);
    }
    if (!bound ||
        (expectCurrent &&
            choice.availability != RuntimeArtworkAvailability.current)) {
      _progress[id] = (
        mapId: id,
        stage: RuntimeArtworkStage.failed,
        message: 'Could not open downloaded map artwork.',
      );
    }
    _reapRetiredSources(force: true);
    _notify();
  }

  /// Reads only from the immutable, currently retained local namespace.
  Future<ByteData> readAsset(String path) async {
    final relative = path.substring(localArtworkAssetPrefix.length);
    final parts = relative.split('/');
    if (parts.length < 3) {
      throw const FormatException('Invalid local artwork asset');
    }
    final key = '${parts[0]}/${parts[1]}';
    final owner = _generations[key];
    if (owner == null) {
      throw const FormatException('Local artwork lease is no longer available');
    }
    final bytes = await owner.readAsset(relative.substring(key.length + 1));
    return ByteData.sublistView(bytes);
  }

  void _reapRetiredSources({bool force = false}) {
    final version = _maps.artworkGeneration;
    if (!force && _observedArtwork == version) return;
    _observedArtwork = version;
    _generations.removeWhere((key, generation) {
      final id = generation.map.id;
      if (key == _wanted[id] ||
          identical(_maps.pack?.byId[id], generation.map)) {
        return false;
      }
      final closing = generation.close();
      _released.add(closing);
      closing.whenComplete(() => _released.remove(closing)).ignore();
      return true;
    });
  }

  void _notify() {
    if (!_closed) notifyListeners();
  }

  /// Drains the install before releasing its HTTP and profile dependencies.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _maps.removeListener(_reapRetiredSources);
    _installer.cancel();
    try {
      await _opening;
      await _running;
    } finally {
      await Future.wait([
        ..._released,
        for (final source in _generations.values) source.close(),
      ]);
      _generations.clear();
      dispose();
    }
  }
}

// AssetBundle stays on the UI isolate; only checked control documents are
// transferred, and the large JSON decode and plan construction run off it.
Future<RuntimeArtworkPlan> _loadReleasePlan() async {
  final requests = ReceivePort();
  final receive = requests.sendPort;
  final subscription = requests.listen((request) async {
    if (request case (final String path, final SendPort reply)) {
      try {
        final bytes = await rootBundle.load(path);
        reply.send(
          TransferableTypedData.fromList([Uint8List.sublistView(bytes)]),
        );
      } catch (_) {
        reply.send(null);
      }
    }
  });
  try {
    return await _buildPlanOffUi(receive);
  } finally {
    await subscription.cancel();
    requests.close();
  }
}

Future<RuntimeArtworkPlan> _buildPlanOffUi(SendPort parent) => Isolate.run(
  () => RuntimeArtworkPlan.load((path) async {
    final reply = ReceivePort();
    parent.send((path, reply.sendPort));
    final response = await reply.first;
    if (response is TransferableTypedData) {
      return response.materialize().asUint8List();
    }
    throw FormatException('Unavailable artwork control asset $path');
  }),
);
