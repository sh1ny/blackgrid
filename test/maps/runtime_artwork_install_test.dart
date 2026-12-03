import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:targrid/maps/runtime_artwork_install.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_store.dart';
import 'package:test/test.dart';

import 'support/runtime_artwork_fixture.dart';

void main() {
  late ({RuntimeArtworkPlan plan, Map<Uri, Uint8List> originals}) a;
  late ({RuntimeArtworkPlan plan, Map<Uri, Uint8List> originals}) b;
  late Directory profile;
  late RuntimeArtworkStore store;

  setUpAll(() async {
    a = await syntheticArtwork();
    b = await syntheticArtwork(revision: 2);
  });
  setUp(() async {
    profile = await Directory.systemTemp.createTemp('targrid-map-install-');
    addTearDown(() => profile.delete(recursive: true));
    store = RuntimeArtworkStore(profile);
  });

  test('publishes Factory before Customs finishes and preserves an interrupted earlier Customs on restart', () async {
    final older = a.plan.maps['customs']!;
    await RuntimeArtworkInstaller(
      store,
      _Http.originals(
        a.originals,
        allow: (uri) => uri.host == 'assets.tarkov.dev',
      ),
    ).install(a.plan);
    expect(
      await _availability(store, older),
      RuntimeArtworkAvailability.current,
    );
    final updating = b.plan.maps['customs']!;
    final before = await store.resolve(updating, bundled: false);
    final oldId = before.generation!.identity;
    expect(before.availability, RuntimeArtworkAvailability.earlier);
    await before.generation!.close();

    final inside = Completer<void>();
    final seen = <Uri>[];
    final client = _Http((request) async {
      seen.add(request.url);
      if (request.url.host != 'assets.tarkov.dev') {
        return _response(
          b.originals[request.url],
          allow: request.url.path.endsWith('/factory.svg'),
        );
      }
      final body = StreamController<Uint8List>(onListen: inside.complete);
      unawaited(
        (request as http.AbortableRequest).abortTrigger!.then((_) async {
          body.addError(http.RequestAbortedException(request.url));
          await body.close();
        }),
      );
      return http.StreamedResponse(body.stream, 200);
    });
    final installer = RuntimeArtworkInstaller(store, client);
    final started = installer.install(b.plan);
    await inside.future;
    expect(
      await _availability(store, b.plan.maps['factory']!),
      RuntimeArtworkAvailability.current,
    );
    expect(identical(installer.install(b.plan), started), isTrue);
    installer.cancel();
    expect(await started, RuntimeArtworkRun.stopped);
    expect(seen.where((url) => url.host == 'assets.tarkov.dev'), hasLength(1));
    final reopened = RuntimeArtworkStore(profile);
    final kept = await reopened.resolve(updating, bundled: false);
    expect(kept.generation!.identity, oldId);
    expect(kept.availability, RuntimeArtworkAvailability.earlier);
    await kept.generation!.close();
    expect(
      await _availability(reopened, b.plan.maps['factory']!),
      RuntimeArtworkAvailability.current,
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('rejects a wrong SVG hash, keeps its old map and installs independent Customs', () async {
    await RuntimeArtworkInstaller(
      store,
      _Http.originals(a.originals),
    ).install(a.plan);
    final factory = b.plan.maps['factory']!.sources.values.single;
    final errors = <RuntimeArtworkProgress>[];
    final httpClient = _Http(
      (request) async => _response(
        request.url == factory.uri
            ? Uint8List.fromList([0, 1, 2, 3])
            : b.originals[request.url],
      ),
    );
    await RuntimeArtworkInstaller(
      store,
      httpClient,
    ).install(b.plan, onProgress: errors.add);
    expect(
      errors.where((event) => event.mapId == 'factory').last.stage,
      RuntimeArtworkStage.failed,
    );
    expect(
      await _availability(store, b.plan.maps['factory']!),
      RuntimeArtworkAvailability.earlier,
    );
    expect(
      await _availability(store, b.plan.maps['customs']!),
      RuntimeArtworkAvailability.current,
    );
    expect(
      await File('${store.cacheDirectory.path}/${factory.sha256}').exists(),
      isFalse,
    );
  });

  test('uses only canonical bytes on disk and downloads again when that cache file is damaged', () async {
    final customs = a.plan.maps['customs']!;
    final blank =
        a.plan.sourcesByHash[customs.outputs.entries
            .singleWhere((e) => e.key.startsWith('evidence/'))
            .value
            .originalSha256]!;
    final alternative = testRgbaPng(Uint8List(256 * 256 * 4)..[0] = 77);
    final requested = <Uri>[];
    final client = _Http((request) async {
      requested.add(request.url);
      return _response(
        request.url == blank.uri ? alternative : a.originals[request.url],
      );
    });
    await RuntimeArtworkInstaller(store, client).install(a.plan);
    final canonical = File('${store.cacheDirectory.path}/${blank.sha256}');
    expect(fixtureSha(await canonical.readAsBytes()), blank.png!.fileSha256);
    expect(requested.where((uri) => uri == blank.uri), hasLength(1));
    final installed = (await store.resolve(
      customs,
      bundled: false,
    )).generation!;
    final tile = installed.outputs.keys.firstWhere(
      (path) => path.startsWith('artwork/'),
    );
    await installed.close();
    await File('${installed.directory.path}/$tile').writeAsBytes([1]);
    await canonical.writeAsBytes([1]);
    await RuntimeArtworkInstaller(
      RuntimeArtworkStore(profile),
      client,
    ).install(a.plan);
    expect(requested.where((uri) => uri == blank.uri), hasLength(2));
    expect(fixtureSha(await canonical.readAsBytes()), blank.png!.fileSha256);
    expect(
      await _availability(store, customs),
      RuntimeArtworkAvailability.current,
    );
  });

  test('an interrupted map resumes from the verified source cache', () async {
    final map = a.plan.maps['customs']!;
    final pins = map.sources.values
        .map((source) => source.sha256)
        .toSet()
        .map((hash) => a.plan.sourcesByHash[hash]!)
        .toList();
    final good = pins.first;
    final held = pins.last;
    expect(good.uri, isNot(held.uri));
    await store.cacheDirectory.create(recursive: true);
    final pin = File('${store.cacheDirectory.path}/${good.sha256}');
    final saved = Completer<void>();
    final events = store.cacheDirectory.watch().listen((event) {
      if (!saved.isCompleted && pin.existsSync()) saved.complete();
    });
    final startedBody = Completer<void>();
    final client = _Http((request) async {
      if (request.url != held.uri) return _response(a.originals[request.url]);
      final body = StreamController<Uint8List>(onListen: startedBody.complete);
      unawaited(
        (request as http.AbortableRequest).abortTrigger!.then((_) async {
          body.addError(http.RequestAbortedException(request.url));
          await body.close();
        }),
      );
      return http.StreamedResponse(body.stream, 200);
    });
    final installer = RuntimeArtworkInstaller(store, client);
    final interrupted = installer.install(a.plan);
    try {
      await Future.wait([startedBody.future, saved.future]);
    } finally {
      installer.cancel();
      await events.cancel();
    }
    expect(await interrupted, RuntimeArtworkRun.stopped);
    expect(fixtureSha(await pin.readAsBytes()), good.sha256);
    expect(
      await _availability(store, map),
      RuntimeArtworkAvailability.unavailable,
    );
    final fetched = <Uri>[];
    final retry = RuntimeArtworkInstaller(
      RuntimeArtworkStore(profile),
      _Http((request) async {
        fetched.add(request.url);
        return _response(a.originals[request.url]);
      }),
    );
    expect(await retry.install(a.plan), RuntimeArtworkRun.complete);
    expect(fetched, contains(held.uri));
    expect(fetched, isNot(contains(good.uri)));
    expect(await _availability(store, map), RuntimeArtworkAvailability.current);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'a second writer does not request anything and later uses published maps',
    () async {
      final locked = (await store.tryLockWriter())!;
      final secondStore = RuntimeArtworkStore(profile);
      final calls = <Uri>[];
      final client = _Http((request) async {
        calls.add(request.url);
        return _response(a.originals[request.url]);
      });
      try {
        expect(
          await RuntimeArtworkInstaller(secondStore, client).install(a.plan),
          RuntimeArtworkRun.busy,
        );
        expect(calls, isEmpty);
      } finally {
        await locked.close();
      }
      await RuntimeArtworkInstaller(
        store,
        _Http.originals(a.originals),
      ).install(a.plan);
      expect(
        await RuntimeArtworkInstaller(secondStore, client).install(a.plan),
        RuntimeArtworkRun.complete,
      );
      expect(calls, isEmpty);
    },
  );
}

class _Http extends http.BaseClient {
  _Http(this.respond);
  _Http.originals(Map<Uri, Uint8List> originals, {bool Function(Uri)? allow})
    : this(
        (request) async => _response(
          originals[request.url],
          allow: allow?.call(request.url) ?? true,
        ),
      );
  final Future<http.StreamedResponse> Function(http.BaseRequest) respond;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      respond(request);
}

http.StreamedResponse _response(Uint8List? bytes, {bool allow = true}) =>
    allow && bytes != null
    ? http.StreamedResponse(Stream.value(bytes), 200)
    : http.StreamedResponse(const Stream.empty(), 503);

Future<RuntimeArtworkAvailability> _availability(
  RuntimeArtworkStore store,
  RuntimeArtworkMap map,
) async {
  final choice = await store.resolve(map, bundled: false);
  await choice.generation?.close();
  return choice.availability;
}
