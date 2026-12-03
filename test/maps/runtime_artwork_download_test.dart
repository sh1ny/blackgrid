import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:targrid/maps/runtime_artwork_download.dart';
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:test/test.dart';

void main() {
  late RuntimeArtworkPlan plan;
  late RuntimeArtworkSource source;
  late Uint8List original;

  setUpAll(() async {
    plan = await RuntimeArtworkPlan.load((path) => File(path).readAsBytes());
    source = plan.maps['interchange']!.sources.values.single;
    original = await _original(plan, source);
  });

  test(
    'requests the pinned carrier with fixed headers and no credentials',
    () async {
      final client = _Http((request) async {
        expect(request.url, source.uri);
        expect(request.method, 'GET');
        expect(request.followRedirects, isFalse);
        expect(request.headers['Accept'], 'image/svg+xml');
        expect(request.headers['Accept-Encoding'], 'identity');
        expect(request.headers.containsKey('Authorization'), isFalse);
        expect(request.headers.containsKey('If-None-Match'), isFalse);
        return http.StreamedResponse(Stream.value(original), 200);
      });
      final verified = <Uint8List>[];
      await RuntimeArtworkDownloader(client).acquire(
        [source],
        cached: (_) async => false,
        save: (_, bytes) async {
          verified.add(bytes);
        },
      );
      expect(verified.single, original);
    },
  );

  test('refuses disallowed targets before making requests', () async {
    const targets = [
      'https://other.invalid/the-hideout/tarkov-dev-svg-maps/5a8b6115d1c0cf56f2ebaac1a96fa5ae3074d178/Interchange.svg',
      'http://raw.githubusercontent.com/the-hideout/tarkov-dev-svg-maps/5a8b6115d1c0cf56f2ebaac1a96fa5ae3074d178/Interchange.svg',
      'https://player@raw.githubusercontent.com/the-hideout/tarkov-dev-svg-maps/5a8b6115d1c0cf56f2ebaac1a96fa5ae3074d178/Interchange.svg',
      'https://raw.githubusercontent.com:443/the-hideout/tarkov-dev-svg-maps/5a8b6115d1c0cf56f2ebaac1a96fa5ae3074d178/Interchange.svg',
    ];
    for (final target in targets) {
      Future<Uint8List> read(String path) async {
        final file = File(path);
        final bytes = await file.readAsBytes();
        if (!path.endsWith('/evidence/sources.json')) return bytes;
        return Uint8List.fromList(
          utf8.encode(
            utf8.decode(bytes).replaceFirst(source.uri.toString(), target),
          ),
        );
      }

      await expectLater(
        RuntimeArtworkPlan.load(read),
        throwsFormatException,
        reason: target,
      );
    }
  });

  test('refuses a redirect even to another approved carrier', () async {
    final client = _Http(
      (request) async => http.StreamedResponse(
        const Stream.empty(),
        302,
        headers: {'location': source.uri.toString()},
      ),
    );
    final downloader = RuntimeArtworkDownloader(client);
    await expectLater(_acquire(downloader, [source]), throwsException);
    await expectLater(_acquire(downloader, [source]), throwsException);
    expect(client.requests, [source.uri]);
  });

  test('deduplicates and never has more than four requests active', () async {
    final six = plan.sourcesByHash.values
        .where((item) => item.png == null)
        .take(6)
        .toList();
    final originals = {
      for (final item in six) item.uri: await _original(plan, item),
    };
    final fourStarted = Completer<void>();
    final finish = Completer<void>();
    var active = 0;
    var peak = 0;
    final client = _Http((request) async {
      peak = math.max(peak, ++active);
      if (active == 4) fourStarted.complete();
      await finish.future;
      active--;
      return http.StreamedResponse(Stream.value(originals[request.url]!), 200);
    });
    final saved = <String>[];
    final pending = RuntimeArtworkDownloader(client).acquire(
      [...six, six.first],
      cached: (_) async => false,
      save: (source, _) async {
        saved.add(source.sha256);
      },
    );
    await fourStarted.future;
    finish.complete();
    await pending;
    expect(peak, 4);
    expect(saved, unorderedEquals(six.map((item) => item.sha256)));
    expect(client.requests, unorderedEquals(six.map((item) => item.uri)));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'rejects a streamed body or aggregate overflow without admitting it',
    () async {
      final chunks = [Uint8List(3), Uint8List(3)];
      for (final ({int body, int run, Matcher failure}) bounds in [
        (
          body: 5,
          run: 13,
          failure: isA<Exception>().having(
            (e) => e.toString(),
            'reason',
            contains('response limit'),
          ),
        ),
        (
          body: 9,
          run: 5,
          failure: isA<Exception>().having(
            (e) => e.toString(),
            'reason',
            contains('installation limit'),
          ),
        ),
      ]) {
        final client = _Http(
          (_) async => http.StreamedResponse(Stream.fromIterable(chunks), 200),
        );
        final downloader = RuntimeArtworkDownloader(
          client,
          bodyLimit: bounds.body,
          runLimit: bounds.run,
        );
        await expectLater(
          _acquire(downloader, [source]),
          throwsA(bounds.failure),
        );
        expect(client.requests, [source.uri]);
      }
    },
  );

  test('aborts a started transfer before it writes a source', () async {
    final entered = Completer<void>();
    final aborted = Completer<void>();
    final client = _Http((request) async {
      final abort = (request as http.AbortableRequest).abortTrigger!;
      final body = StreamController<Uint8List>(onListen: entered.complete);
      unawaited(
        abort.then((_) async {
          aborted.complete();
          body.addError(http.RequestAbortedException(request.url));
          await body.close();
        }),
      );
      return http.StreamedResponse(body.stream, 200);
    });
    final downloader = RuntimeArtworkDownloader(client);
    final finished = expectLater(
      _acquire(downloader, [source]),
      throwsException,
    );
    await entered.future;
    downloader.cancel();
    await aborted.future;
    await finished;
  }, timeout: const Timeout(Duration(minutes: 2)));
}

class _Http extends http.BaseClient {
  _Http(this.respond);
  final Future<http.StreamedResponse> Function(http.BaseRequest) respond;
  final requests = <Uri>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request.url);
    return respond(request);
  }
}

Future<Uint8List> _original(
  RuntimeArtworkPlan plan,
  RuntimeArtworkSource source,
) =>
    File('assets/maps/versions/${plan.version}/evidence/${source.path}')
        .readAsBytes();

Future<void> _acquire(
  RuntimeArtworkDownloader downloader,
  List<RuntimeArtworkSource> sources,
) => downloader.acquire(
  sources,
  cached: (_) async => false,
  save: (source, _) async {
    fail('Unexpected admitted source ${source.path}');
  },
);
