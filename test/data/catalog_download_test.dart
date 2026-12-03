import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:targrid/application/catalog_controller.dart';
import 'package:targrid/data/catalog_client.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:test/test.dart';

import '../fixtures/m1/catalog/fixture.dart';
import 'support/reopenable_database.dart';

const _mib = 1024 * 1024;
const _itemsLimit = 32 * _mib;
const _otherLimit = 4 * _mib;
const _keptInvalid =
    'Item data from tarkov.dev was incomplete or invalid. '
    'The last item data is still in use.';

void main() {
  late _DownloadRig rig;
  setUp(() async {
    rig = _DownloadRig(await ReopenableDatabase.open());
    addTearDown(rig.close);
  });

  test(
    'each byte limit accepts an exact body and rejects one more byte',
    () async {
      await rig.controller.setMode(GameMode.pvp);
      for (final (endpoint, limit) in [
        ('items', _itemsLimit),
        ('tasks_en', _otherLimit),
      ]) {
        var bodyLength = limit;
        rig.transport.answers[endpoint] = (_) => http.StreamedResponse(
          _padded(rig.transport.text[endpoint]!, bodyLength),
          200,
        );
        await rig.controller.refresh();
        expect(rig.controller.status, CatalogStatus.current, reason: endpoint);
        final before = rig.controller.snapshot!.revision;
        bodyLength++;
        await rig.controller.refresh();
        expect(rig.controller.error, _keptInvalid, reason: endpoint);
        expect(rig.controller.snapshot!.revision, before);
        rig.transport.answers.clear();
      }
    },
  );

  for (final (endpoint, label) in [
    ('items', 'required'),
    ('items_en', 'dictionary'),
  ]) {
    test('$label oversize stops streaming and preserves the catalog', () async {
      final before = await rig.seed();
      var readTail = false;
      rig.transport.answers[endpoint] = (_) => http.StreamedResponse(
        _padded(
          rig.transport.text[endpoint]!,
          (endpoint == 'items' ? _itemsLimit : _otherLimit) + 1,
          tail: () => readTail = true,
        ),
        200,
        headers: {'etag': '"oversize"'},
      );

      await rig.controller.refresh();

      expect(rig.controller.error, _keptInvalid);
      expect(readTail, isFalse);
      await rig.expectKept(before);
      rig.transport.answers.clear();
      await rig.controller.refresh();
      expect(rig.transport.sent[endpoint], _tag(endpoint));
    });
  }

  test('gzip is refused when only its decoded body exceeds the cap', () async {
    final before = await rig.seed();
    final text = utf8.encode(rig.transport.text['items_en']!);
    final body = Uint8List(_otherLimit + 1)
      ..setRange(0, text.length, text)
      ..fillRange(text.length, _otherLimit + 1, 0x20);
    final encoded = gzip.encode(body);
    expect(encoded.length, lessThan(_otherLimit));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
      request.response.contentLength = encoded.length;
      request.response.add(encoded);
      await request.response.close();
    });
    final ioClient = IOClient(HttpClient()..findProxy = (_) => 'DIRECT');
    addTearDown(ioClient.close);
    rig.transport.answers['items_en'] = (request) => ioClient.send(
      http.AbortableRequest(
        'GET',
        Uri.http('127.0.0.1:${server.port}', '/items_en'),
        abortTrigger: (request as http.Abortable).abortTrigger,
      ),
    );

    await rig.controller.refresh();

    expect(rig.controller.error, _keptInvalid);
    await rig.expectKept(before);
  });

  test('304 after reopening keeps facts and renews authority', () async {
    final before = await rig.seed();
    await rig.reopen();
    rig.now = before.observedAt.add(const Duration(days: 3));
    await rig.controller.setMode(GameMode.pvp);
    expect(rig.controller.status, CatalogStatus.stale);
    rig.transport.notModified();

    await rig.controller.refresh();

    expect(rig.transport.sent, {
      for (final key in rig.transport.text.keys) key: _tag(key),
    });
    final after = rig.controller.snapshot!;
    expect(rig.controller.status, CatalogStatus.current);
    expect(after.revision, before.revision);
    expect(after.items['item-a']!.fleaPrice, before.items['item-a']!.fleaPrice);
    expect(after.observedAt, rig.now);
    expect(
      after.authoritativeAt(rig.now.add(const Duration(hours: 24))),
      isTrue,
    );
    expect(
      after.authoritativeAt(rig.now.add(const Duration(hours: 25))),
      isFalse,
    );
    await rig.reopen();
    final reopened = await rig.store.db.loadCatalog(GameMode.pvp);
    expect(reopened!.toJson(), after.toJson());
    await rig.controller.setMode(GameMode.pvp);
    await rig.controller.refresh();
    expect(rig.transport.sent['items'], _tag('items'));
  });

  test(
    'mixed 200 and 304 replaces data and commits the matching validators',
    () async {
      final before = await rig.seed();
      rig.transport.notModified();
      rig.transport.answers['items'] = (_) =>
          rig.changedItems(512, etag: 'W/"items-next"');
      rig.transport.answers['tasks'] = (_) =>
          _json(rig.transport.text['tasks']!);
      rig.transport.answers['traders'] = (_) =>
          _notModified(etag: '"traders-next"');

      await rig.controller.refresh();

      final after = rig.controller.snapshot!;
      expect(rig.controller.status, CatalogStatus.current);
      expect(after.revision, isNot(before.revision));
      expect(after.items['item-a']!.fleaPrice, 512);
      expect(after.traders['trader-a']!.name, before.traders['trader-a']!.name);
      await rig.reopen();
      await rig.controller.setMode(GameMode.pvp);
      expect(rig.controller.snapshot!.items['item-a']!.fleaPrice, 512);
      rig.transport.notModified();
      rig.transport.answers['tasks'] = (_) =>
          _json(rig.transport.text['tasks']!);
      await rig.controller.refresh();
      expect(rig.controller.status, CatalogStatus.current);
      expect(rig.transport.sent['items'], 'W/"items-next"');
      expect(rig.transport.sent['traders'], '"traders-next"');
      expect(rig.transport.sent['tasks'], isNull);
    },
  );

  test('a 304 cannot use another mode\'s catalog', () async {
    final before = await rig.seed();
    await rig.controller.setMode(GameMode.pve);
    rig.transport.answers['items'] = (_) => _notModified();

    await rig.controller.refresh();

    expect(rig.transport.sent['items'], isNull);
    expect(rig.controller.status, CatalogStatus.failed);
    expect(
      rig.controller.error,
      'Item data could not be downloaded: tarkov.dev answered with an error. '
      'No item data is available yet.',
    );
    expect(await rig.store.db.loadCatalog(GameMode.pve), isNull);
    expect(
      (await rig.store.db.loadCatalog(GameMode.pvp))!.revision,
      before.revision,
    );
    await rig.controller.setMode(GameMode.pvp);
    rig.transport.notModified();
    await rig.controller.refresh();
    expect(rig.transport.sent['items'], _tag('items'));
    expect(rig.controller.status, CatalogStatus.current);
  });

  test('invalid 200 keeps the stored catalog and validator', () async {
    final before = await rig.seed();
    rig.transport.answers['items'] = (_) =>
        _json('{"data":{}}', etag: '"bad-items"');

    await rig.controller.refresh();

    expect(rig.controller.error, _keptInvalid);
    await rig.expectKept(before);
    rig.transport.notModified();
    await rig.controller.refresh();
    expect(rig.transport.sent['items'], _tag('items'));
    expect(rig.controller.status, CatalogStatus.current);
  });

  test('failed active catalog write rolls back its new validator', () async {
    final before = await rig.seed();
    await rig.store.abortNextInsert('active_catalogs');
    rig.transport.answers['items'] = (_) =>
        rig.changedItems(512, etag: '"items-next"');

    await rig.controller.refresh();

    expect(rig.controller.error, startsWith('Item data could not be saved'));
    await rig.expectKept(before);
    await rig.reopen();
    await rig.controller.setMode(GameMode.pvp);
    rig.transport.notModified();
    await rig.controller.refresh();
    expect(rig.transport.sent['items'], _tag('items'));
    expect(rig.controller.status, CatalogStatus.current);
  });
}

String _tag(String endpoint) => '"$endpoint-v1"';

http.StreamedResponse _json(String body, {String? etag}) =>
    http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      200,
      headers: {'content-type': 'application/json', 'etag': ?etag},
    );

http.StreamedResponse _notModified({String? etag}) =>
    http.StreamedResponse(const Stream.empty(), 304, headers: {'etag': ?etag});

Stream<List<int>> _padded(
  String text,
  int length, {
  void Function()? tail,
}) async* {
  final json = utf8.encode(text);
  yield json;
  final spaces = Uint8List(64 * 1024)..fillRange(0, 64 * 1024, 0x20);
  var rest = length - json.length;
  while (rest >= spaces.length) {
    yield spaces;
    rest -= spaces.length;
  }
  if (rest > 0) yield Uint8List.sublistView(spaces, 0, rest);
  if (tail != null) {
    tail();
    yield const [0x20];
  }
}

class _CatalogTransport extends http.BaseClient {
  final text = wireFixture().map(
    (key, value) => MapEntry(key, jsonEncode(value)),
  );
  final answers =
      <String, FutureOr<http.StreamedResponse> Function(http.BaseRequest)>{};
  final sent = <String, String?>{};

  void notModified() {
    answers.clear();
    for (final key in text.keys) {
      answers[key] = (_) => _notModified();
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final key = request.url.pathSegments.last;
    sent[key] = request.headers['If-None-Match'];
    return answers[key]?.call(request) ?? _json(text[key]!, etag: _tag(key));
  }
}

class _DownloadRig {
  _DownloadRig(this.store) {
    controller = _controller();
  }

  final ReopenableDatabase store;
  final transport = _CatalogTransport();
  var now = fixtureNow;
  late CatalogController controller;

  CatalogController _controller() => CatalogController(
    store: store.db,
    client: CatalogClient(client: transport, clock: () => now),
    clock: () => now,
  );

  Future<CatalogSnapshot> seed() async {
    await controller.setMode(GameMode.pvp);
    await controller.refresh();
    expect(controller.status, CatalogStatus.current);
    return controller.snapshot!;
  }

  Future<void> expectKept(CatalogSnapshot before) async {
    expect(controller.status, CatalogStatus.stale);
    expect(controller.snapshot!.toJson(), before.toJson());
    expect(
      (await store.db.loadCatalog(before.mode))!.toJson(),
      before.toJson(),
    );
  }

  Future<void> reopen() async {
    controller.dispose();
    await store.reopen();
    controller = _controller();
  }

  http.StreamedResponse changedItems(int price, {required String etag}) {
    final items = jsonDecode(transport.text['items']!) as Map<String, dynamic>;
    (items['data']['items']['item-a'] as Map)['avg24hPrice'] = price;
    return _json(jsonEncode(items), etag: etag);
  }

  Future<void> close() async {
    controller.dispose();
    transport.close();
    await store.delete();
  }
}
