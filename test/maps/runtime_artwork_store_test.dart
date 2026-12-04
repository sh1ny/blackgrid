import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:targrid/maps/live_map_normalizer.dart' show canonicalJson;
import 'package:targrid/maps/runtime_artwork_install.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_store.dart';
import 'package:test/test.dart';

import 'support/runtime_artwork_fixture.dart';

typedef Fixture = ({RuntimeArtworkPlan plan, Map<Uri, Uint8List> originals});

void main() {
  late Fixture a, b, c;
  late Directory profile;
  late RuntimeArtworkStore store;
  setUpAll(() async {
    a = await syntheticArtwork();
    b = await syntheticArtwork(revision: 2);
    c = await syntheticArtwork(revision: 3);
  });
  setUp(() async {
    profile = await Directory.systemTemp.createTemp('targrid-map-store-');
    addTearDown(() => profile.delete(recursive: true));
    store = RuntimeArtworkStore(profile);
  });

  test(
    'ignores staging and chooses current, earlier, or unavailable local art',
    () async {
      final old = a.plan.maps['factory']!;
      final current = b.plan.maps['factory']!;
      await Directory('${profile.path}/map-art/staging/work-interrupted')
          .create(recursive: true);
      expect(
        (await store.resolve(old)).availability,
        RuntimeArtworkAvailability.unavailable,
      );
      await _install(store, (
        plan: a.plan,
        originals: Map.of(a.originals)
          ..removeWhere((uri, _) => !uri.path.endsWith('/factory.svg')),
      ));
      expect(
        (await store.resolve(a.plan.maps['customs']!)).availability,
        RuntimeArtworkAvailability.unavailable,
      );
      final selected = await store.resolve(old);
      expect(selected.availability, RuntimeArtworkAvailability.current);
      final installed = selected.generation!;
      final vec = installed.outputs.keys.firstWhere(
        (path) => path.endsWith('.vec'),
      );
      expect(
        fixtureSha(await installed.readAsset(vec)),
        old.outputs[vec]!.originalSha256,
      );
      await installed.close();
      final earlier = await store.resolve(current);
      expect(earlier.availability, RuntimeArtworkAvailability.earlier);
      await earlier.generation!.close();
      await File('${installed.directory.path}/$vec').writeAsBytes([1]);
      final rejected = await store.resolve(current);
      expect(rejected.availability, RuntimeArtworkAvailability.unavailable);
      expect(rejected.rejectedLocal, isTrue);
    },
  );

  test(
    'a failed directory rename leaves the last good map published',
    () async {
      await _install(store, a);
      final old = (await store.resolve(a.plan.maps['factory']!)).generation!;
      final previous = old.identity;
      await old.close();
      var attempted = false;
      final locked = RuntimeArtworkStore(
        profile,
        rename: (stage, destination) async {
          attempted = true;
          expect(await File('${stage.path}/receipt.json').exists(), isTrue);
          throw FileSystemException('Rename refused', destination);
        },
      );
      final run = await RuntimeArtworkInstaller(
        locked,
        _FixtureClient(b.originals),
      ).install(b.plan);
      expect(attempted, isTrue);
      expect(run, RuntimeArtworkRun.stopped);
      final retained = await RuntimeArtworkStore(profile)
          .resolve(b.plan.maps['factory']!);
      expect(retained.availability, RuntimeArtworkAvailability.earlier);
      expect(retained.generation!.identity, previous);
      await retained.generation!.close();
    },
  );

  test('a canonical receipt is current only when its files use the stated representation', () async {
    final map = a.plan.maps['customs']!;
    final hash = map.outputs.entries
        .singleWhere((e) => e.key.startsWith('evidence/'))
        .value
        .originalSha256;
    final blank = a.plan.sourcesByHash[hash]!;
    await _install(
      store,
      a,
      overrides: {blank.uri: testRgbaPng(Uint8List(256 * 256 * 4)..[0] = 100)},
    );
    final choice = await store.resolve(map);
    expect(choice.availability, RuntimeArtworkAvailability.current);
    final local = choice.generation!;
    final file = File('${local.directory.path}/receipt.json');
    await local.close();
    final receipt = jsonDecode(await file.readAsString()) as Map;
    final payload = receipt['payload'] as Map;
    (payload['canonicalSources'] as Map).clear();
    receipt['sha256'] = fixtureSha(utf8.encode(canonicalJson(payload)));
    await file.writeAsString(jsonEncode(receipt));
    expect(
      (await store.resolve(map)).availability,
      RuntimeArtworkAvailability.unavailable,
    );
  });

  test('a validly sealed receipt cannot opt into an unsupported preparation format', () async {
    final map = a.plan.maps['factory']!;
    await _install(store, a);
    final local = (await store.resolve(map)).generation!;
    final file = File('${local.directory.path}/receipt.json');
    await local.close();
    final receipt = jsonDecode(await file.readAsString()) as Map;
    final payload = receipt['payload'] as Map;
    payload['preparationVersion'] = 4;
    receipt['sha256'] = fixtureSha(utf8.encode(canonicalJson(payload)));
    await file.writeAsString(jsonEncode(receipt));
    expect(
      (await store.resolve(map)).availability,
      RuntimeArtworkAvailability.unavailable,
    );
  });

  test(
    'an old generation leased by a different process cannot be pruned',
    () async {
      await _install(store, a);
      final first = (await store.resolve(a.plan.maps['factory']!)).generation!;
      final lockPath =
          '${profile.path}/map-art/leases/factory/${first.identity}.lock';
      await first.close();
      final process = await Process.start('dart', [
        'run',
        'test/maps/support/hold_artwork_lock.dart',
        lockPath,
      ], runInShell: Platform.isWindows);
      final errors = process.stderr.transform(utf8.decoder).join();
      try {
        final signal = await process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first;
        expect(signal, 'locked');
        await _install(store, b);
        await _install(store, c);
        final chosen = await store.resolve(c.plan.maps['factory']!);
        expect(chosen.availability, RuntimeArtworkAvailability.earlier);
        await chosen.generation!.close();
        expect(await first.directory.exists(), isTrue);
      } finally {
        process.stdin.writeln('release');
        await process.stdin.close();
        expect(await process.exitCode, 0, reason: await errors);
      }
      await _install(store, c);
      final current = await store.resolve(c.plan.maps['factory']!);
      expect(current.availability, RuntimeArtworkAvailability.current);
      await current.generation!.close();
      expect(await first.directory.exists(), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'a leased leftover generation does not block independent maps',
    () async {
      await _install(store, a);
      await _install(store, b);
      const identity = '000000000000-fedcba9876543210';
      final leftover = await Directory(
        '${profile.path}/map-art/maps/factory/$identity',
      ).create();
      final lease = await File(
        '${profile.path}/map-art/leases/factory/$identity.lock',
      ).create();
      final process = await Process.start('dart', [
        'run',
        'test/maps/support/hold_artwork_lock.dart',
        lease.path,
      ], runInShell: Platform.isWindows);
      final errors = process.stderr.transform(utf8.decoder).join();
      try {
        final signal = await process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first;
        expect(signal, 'locked');
        final failed = <String>[];
        final result =
            await RuntimeArtworkInstaller(
              store,
              _FixtureClient(c.originals),
            ).install(
              c.plan,
              onProgress: (progress) {
                if (progress.stage == RuntimeArtworkStage.failed) {
                  failed.add(progress.mapId);
                }
              },
            );
        expect(result, RuntimeArtworkRun.complete);
        expect(failed, ['factory']);
        final customs = await store.resolve(c.plan.maps['customs']!);
        expect(customs.availability, RuntimeArtworkAvailability.current);
        await customs.generation!.close();
        expect(await leftover.exists(), isTrue);
      } finally {
        process.stdin.writeln('release');
        await process.stdin.close();
        expect(await process.exitCode, 0, reason: await errors);
      }
      await _install(store, c);
      final factory = await store.resolve(c.plan.maps['factory']!);
      expect(factory.availability, RuntimeArtworkAvailability.current);
      await factory.generation!.close();
      expect(await leftover.exists(), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

Future<void> _install(
  RuntimeArtworkStore store,
  Fixture fixture, {
  Map<Uri, Uint8List> overrides = const {},
}) async {
  await RuntimeArtworkInstaller(
    store,
    _FixtureClient({...fixture.originals, ...overrides}),
  ).install(fixture.plan);
}

class _FixtureClient extends http.BaseClient {
  _FixtureClient(this.responses);
  final Map<Uri, Uint8List> responses;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = responses[request.url];
    return bytes == null
        ? http.StreamedResponse(const Stream.empty(), 503)
        : http.StreamedResponse(Stream.value(bytes), 200);
  }
}
