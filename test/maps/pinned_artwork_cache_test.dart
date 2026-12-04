import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:targrid/maps/runtime_artwork_cache.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';
import 'package:test/test.dart';

import '../../tool/maps/pinned_artwork.dart';
import 'support/runtime_artwork_fixture.dart';

void main() {
  late Directory root;
  late Directory directory;
  late Uint8List original;
  late Uint8List equivalent;
  late Uint8List canonical;
  late RuntimeArtworkSource source;
  late Map<String, RuntimeArtworkSource> sources;
  Map<String, Object> input(String hash) => {
    'path': 'tiles/customs/Base/4/0/0.png',
    'url': 'https://assets.tarkov.dev/tiles/customs/Base/4/0/0.png',
    'sha256': hash,
  };

  setUp(() async {
    root = await Directory.systemTemp.createTemp('targrid-map-source-cache-');
    addTearDown(() => root.delete(recursive: true));
    directory = Directory('${root.path}/sources');
    final pixels = Uint8List(256 * 256 * 4)..setAll(0, [1, 2, 3, 255]);
    original = testRgbaPng(pixels);
    equivalent = testRgbaPng(pixels..[4] = 100);
    final checked = deriveRuntimePng(original);
    canonical = checked.bytes;
    source = RuntimeArtworkSource.fromRecord(
      input(fixtureSha(original)),
      tile: true,
      png: checked.pin,
    );
    sources = {source.sha256: source};
  });

  File cached(String hash) => File('${directory.path}/$hash');

  test('admits equivalent PNG once, rehashes hits and refuses changed visible pixels', () async {
    var requests = 0;
    var response = equivalent;
    final client = MockClient((request) async {
      requests++;
      expect(request.url, source.uri);
      expect(request.headers['Accept'], 'image/png');
      expect(request.headers['Accept-Encoding'], 'identity');
      expect(request.headers['User-Agent'], 'Targrid/1');
      return http.Response.bytes(response, 200);
    });
    addTearDown(client.close);
    final pinned = PinnedArtworkInputs(directory: directory, client: client);
    final first = await pinned.withSources(
      sources,
      (cache) => cache.read(source),
    );
    expect(first.bytes, canonical);
    final second = await pinned.withSources(
      sources,
      (cache) => cache.read(source),
    );
    expect(second.sha256, source.png!.fileSha256);
    expect(requests, 1);

    await cached(source.sha256).writeAsBytes([1, 2, 3]);
    response = testRgbaPng(Uint8List(256 * 256 * 4)..setAll(0, [1, 2, 4, 255]));
    await expectLater(
      pinned.withSources(sources, (cache) => cache.read(source)),
      throwsA(predicate((e) => '$e'.contains('pixels differ'))),
    );
    expect(requests, 2);
    expect(await cached(source.sha256).exists(), isFalse);
  });

  test(
    'cache-only proof refuses missing or damaged files without transport',
    () async {
      final pinned = PinnedArtworkInputs(
        directory: directory,
        cacheOnly: true,
        client: MockClient(
          (_) async => fail('cache-only mode made an HTTP request'),
        ),
      );
      await expectLater(
        pinned.withSources(sources, (_) async => fail('missing file admitted')),
        throwsA(isA<FileSystemException>()),
      );
      await directory.create();
      final file = cached(source.sha256);
      await file.writeAsBytes([8]);
      await expectLater(
        pinned.withSources(sources, (_) async => fail('damaged file admitted')),
        throwsFormatException,
      );
      expect(await file.readAsBytes(), [8]);
    },
  );

  test('warm proof re-encodes a canonical cache hit and names an encoder migration', () async {
    final pixels = source.png!.pixelsSha256;
    final legacy = RuntimeArtworkSource.fromRecord(
      input(source.sha256),
      tile: true,
      png: (
        pixelsSha256: pixels,
        fileSha256: fixtureSha(equivalent),
        length: equivalent.length,
      ),
    );
    await directory.create();
    await cached(source.sha256).writeAsBytes(equivalent);
    final pinned = PinnedArtworkInputs(directory: directory, cacheOnly: true);
    await expectLater(
      pinned.withSources({
        source.sha256: legacy,
      }, (_) async => fail('encoder drift admitted')),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          allOf(
            contains(source.path),
            contains(source.sha256),
            contains('reviewed encoder migration'),
            isNot(contains('maps:rebuild')),
          ),
        ),
      ),
    );
  });

  test('a failed replacement retains the active admitted source', () async {
    await directory.create();
    await cached(source.sha256).writeAsBytes(original);
    final replacement = RuntimeArtworkSource.fromRecord(
      input(fixtureSha([42])),
      tile: true,
      png: source.png,
    );
    final client = MockClient((_) async => http.Response('', 403));
    addTearDown(client.close);
    final pinned = PinnedArtworkInputs(directory: directory, client: client);
    await expectLater(
      pinned.withSources(
        {replacement.sha256: replacement},
        (_) async => fail('failed replacement admitted'),
        retain: sources.keys,
      ),
      throwsException,
    );
    final stored = await RuntimeArtworkCache(directory).read(source);
    expect(stored.bytes, original);
  });
}
