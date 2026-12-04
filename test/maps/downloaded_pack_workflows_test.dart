@Tags(['qualification'])
@fullRebuildTimeout
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:targrid/maps/artwork_geometry.dart';
import 'package:targrid/maps/artwork_prepare.dart' show VectorEncoder;
import 'package:targrid/maps/downloaded_map_pack.dart';
import 'package:targrid/maps/live_map_normalizer.dart' show canonicalJson;
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';
import 'package:test/test.dart';

import '../../tool/maps/calibration.dart';
import '../../tool/maps/pack.dart';
import '../../tool/maps/pinned_artwork.dart';
import '../../tool/maps/reviewed_artwork.dart';
import '../../tool/maps/runtime_png_pins.dart' as pin_tool;
import '../support/map_preparation_fixtures.dart';
import 'support/runtime_artwork_fixture.dart';

const _metadata = [
  'markers/maps.json',
  'markers/maps_en.json',
  'quests/tasks.json',
  'quests/tasks_en.json',
  'quests/traders.json',
  'quests/traders_en.json',
];

void main() {
  late _Fixture fixture;
  late _Pack pack;

  setUpAll(() async {
    final directory = await Directory.systemTemp.createTemp(
      'downloaded-workflows-',
    );
    addTearDown(() => directory.delete(recursive: true));
    fixture = await _Fixture.build(directory);
  });

  setUp(() async => pack = await fixture.open());

  test('a check names a substituted vector and rebuild restores the original oracle', () async {
    final original = await pack.active();
    final candidate = Directory('${pack.root.path}/substituted');
    await copyPack(original.directory, candidate);
    final manifest = await readManifest(candidate);
    final vectors = _rows(manifest['outputs'])
        .where((row) => row['path'].toString().endsWith('.vec'));
    final target = vectors.first;
    final path = target['path'] as String;
    final expected = target['sha256'];
    target['sha256'] = vectors.firstWhere(
      (row) => row['sha256'] != expected,
    )['sha256'];
    await saveManifest(candidate, manifest);
    final wrong = await promoteCandidate(candidate, pack.packs);
    final declarations = await pack.pubspec.readAsString();

    await expectLater(
      pack.check(),
      throwsA(
        isA<MapPackCheckFailure>().having(
          (failure) => '$failure',
          'report',
          allOf(contains(path), contains('mise run maps:rebuild')),
        ),
      ),
    );
    expect((await pack.active()).id, wrong);
    expect(await pack.pubspec.readAsString(), declarations);

    final log = <String>[];
    final rebuilt = await pack.rebuild(log: log.add);
    expect(rebuilt.id, original.id);
    expect(rebuilt.changed, isTrue);
    expect(log.join('\n'), contains(path));
    expect(log.join('\n'), contains('Artwork changed'));
    expect(_outputs((await pack.active()).manifest)[path], expected);
    await pack.expectOnlyControls();
  });

  test(
    'check and provenance-only rebuild keep the active pins and controls',
    () async {
      final before = await pack.active();
      final outputs = _outputs(before.manifest);
      expect(await pack.check(), contains('reproduced'));
      final log = <String>[];
      final promoted = await pack.rebuild(
        toolchain: {'dart': 'new-provenance'},
        log: log.add,
      );
      expect(promoted.id, isNot(before.id));
      expect(promoted.changed, isFalse);
      expect(promoted.pruned, [before.id]);
      expect(log.single, contains('no owner check'));
      expect(_outputs((await pack.active()).manifest), outputs);
      await pack.expectOnlyControls();
    },
  );

  test(
    'metadata renewal replaces the six bodies but never an artwork pin',
    () async {
      final before = await pack.active();
      final replacement = Directory('${pack.root.path}/metadata');
      for (final name in _metadata) {
        final target = packFile(replacement, name);
        await target.parent.create(recursive: true);
        final bytes = await packFile(
          before.directory,
          'evidence/$name',
        ).readAsString();
        if (name == 'markers/maps.json') {
          final body = jsonDecode(bytes) as Map;
          body['data']['maps']['customs']['spawns'][0]['position']['x'] = 7;
          await target.writeAsString(canonicalJson(body));
        } else {
          await target.writeAsString('$bytes ');
        }
      }
      final renewal = await (await FrozenInputs.fromGeneration(
        before.directory,
      )).withMetadata(replacement);
      final changed = await pack.rebuild(metadata: renewal);
      final after = await pack.active();
      final priorOutputs = _outputs(before.manifest);
      final nextOutputs = _outputs(after.manifest);
      expect(changed.changed, isTrue);
      expect(after.id, isNot(before.id));
      expect(nextOutputs.keys, unorderedEquals(priorOutputs.keys));
      expect(
        nextOutputs.keys.where(
          (path) => nextOutputs[path] != priorOutputs[path],
        ),
        unorderedEquals([
          for (final name in _metadata) 'evidence/$name',
          'evidence/sources.json',
        ]),
      );
      expect(
        _map(after.manifest, 'customs')['markers'],
        isNot(_map(before.manifest, 'customs')['markers']),
      );
      await pack.expectOnlyControls();
    },
  );

  test('a downloaded floor reorder requires a permutation and preserves all artwork pins', () async {
    final before = await pack.active();
    final order = {
      for (final map in _rows(before.manifest['maps']))
        map['id'] as String: [
          for (final floor in _rows(map['floors'])) floor['id'] as String,
        ],
    };
    final floors = order['interchange']!;
    await expectLater(
      pack.rebuild(order: {...order, 'interchange': floors.sublist(1)}),
      throwsA(
        predicate(
          (e) => '$e'.contains(
            'interchange: reviewed floor IDs must be an exact permutation',
          ),
        ),
      ),
    );
    expect((await pack.active()).id, before.id);
    final reviewed = [floors.first, ...floors.skip(1).toList().reversed];
    final promoted = await pack.rebuild(
      order: {...order, 'interchange': reviewed},
    );
    final after = await pack.active();
    expect(promoted.changed, isTrue);
    expect(
      _rows(_map(after.manifest, 'interchange')['floors'])
          .map((floor) => floor['id']),
      reviewed,
    );
    final oldPins = _outputs(before.manifest),
        newPins = _outputs(after.manifest);
    expect(
      newPins.keys.where((path) => newPins[path] != oldPins[path]),
      unorderedEquals(['evidence/calibration.json', 'evidence/sources.json']),
    );
    expect(await pack.check(), contains(after.id));
  });

  test('a failed downloaded rebuild names retained scratch and leaves assets alone', () async {
    final before = await pack.active();
    final declarations = await pack.pubspec.readAsString();
    await expectLater(
      pack.rebuild(
        encode: (_, name) =>
            throw FormatException('invalid compiled component $name'),
      ),
      throwsA(
        isA<MapPackRefreshFailure>().having(
          (error) => error.message,
          'message',
          allOf(
            contains('invalid compiled component'),
            contains('Candidate kept at'),
          ),
        ),
      ),
    );
    final retained = await pack.root
        .list()
        .where((item) => item.path.contains('checked-artwork-'))
        .toList();
    expect(retained, hasLength(1));
    expect((await pack.active()).id, before.id);
    expect(await pack.pubspec.readAsString(), declarations);
  });

  test('staging refuses unreviewed delivery and uses only the approved replacement', () async {
    final before = await pack.active();
    final declarations = await pack.pubspec.readAsString();
    final path = fixture.drawn['path'] as String;
    final replacement = _tile(70);
    final review = fixture.review(replacement);
    final requests = <Uri>[];
    var response = _tile(71);
    final client = MockClient((req) async {
      requests.add(req.url);
      return http.Response.bytes(response, 200);
    });
    addTearDown(client.close);
    final online = PinnedArtworkInputs(directory: pack.cache, client: client);
    await expectLater(
      pack.stage('refused', review, online),
      throwsA(predicate((error) => '$error'.contains('pixels differ'))),
    );
    expect(await Directory('${pack.root.path}/refused').exists(), isFalse);
    expect((await pack.active()).id, before.id);
    expect(await pack.pubspec.readAsString(), declarations);

    response = replacement;
    final stage = await pack.stage('replacement', review, online);
    final output = path.replaceFirst('tiles/', 'artwork/');
    expect(requests, List.filled(2, Uri.parse(fixture.drawn['url'] as String)));
    expect(stage.report.paths, contains(output));
    expect(_outputs(stage.manifest)[output], fixtureSha(replacement));
    final source = _rows(
      (await _readObject(
        packFile(stage.candidate, 'evidence/sources.json'),
      ))['sources'],
    ).singleWhere((row) => row['path'] == path);
    expect(source['sha256'], fixtureSha(replacement));
    expect((await pack.active()).id, before.id);
    expect(await pack.pubspec.readAsString(), declarations);
    expect(await pack.check(), contains(before.id));
    final rebuilt = await pack.rebuild();
    expect(rebuilt.id, before.id);
    final isolated = Directory('${pack.root.path}/staged-controls');
    final stageId = await promoteCandidate(stage.candidate, isolated);
    expect(
      await checkActive(
        isolated,
        toolchain: fixtureToolchain,
        artworkInputs: pack.offline,
      ),
      contains(stageId),
    );
  });

  test(
    'an evidence-only stage changes provenance without changing artwork',
    () async {
      final before = await pack.active();
      final stage = await pack.stage(
        'relabelled',
        fixture.review(fixture.drawnBytes),
        pack.offline,
      );
      expect(stage.report.paths, ['evidence/sources.json']);
      expect(stage.report.valueKeys, ['sourceGeneration']);
      expect((await pack.active()).id, before.id);
    },
  );

  test('encoder migration re-encodes a legacy cache hit without changing reviewed pixels', () async {
    final before = await pack.active();
    final candidate = Directory('${pack.root.path}/legacy-encoder');
    await copyPack(before.directory, candidate);
    final manifest = await readManifest(candidate);
    final blank = fixture.blankHash;
    final approved = fixture.pins[blank]!;
    final legacyBytes = testRgbaPng(Uint8List(256 * 256 * 4)..[0] = 87);
    final legacy = (
      pixelsSha256: approved.pixelsSha256,
      fileSha256: fixtureSha(legacyBytes),
      length: legacyBytes.length,
    );
    final pinBytes = encodeRuntimePngPins({...fixture.pins, blank: legacy});
    await packFile(candidate, mapPngPinsPath).writeAsBytes(pinBytes);
    _rows(manifest['outputs'])
            .singleWhere((row) => row['path'] == mapPngPinsPath)['sha256'] =
        fixtureSha(pinBytes);
    await saveManifest(candidate, manifest);
    final old = await promoteCandidate(candidate, pack.packs);
    final cached = File('${pack.cache.path}/$blank');
    await cached.writeAsBytes(legacyBytes);
    await expectLater(
      pack.check(),
      throwsA(predicate((e) => '$e'.contains('encoder migration'))),
    );

    final migration = ReviewedArtwork.parse({
      'schemaVersion': 1,
      'encoderMigration': true,
      'sources': [],
      'pins': [_pinRow(blank, approved)],
    });
    await cached.delete();
    for (final (name, bytes) in [
      ('cold-encoder', null),
      ('damaged-encoder', [1]),
    ]) {
      if (bytes != null) await cached.writeAsBytes(bytes);
      await expectLater(
        pack.stage(name, migration, pack.offline),
        throwsA(
          isA<FormatException>().having(
            (failure) => failure.message,
            'message',
            allOf(
              contains(blank),
              contains('previously approved map toolchain'),
            ),
          ),
        ),
      );
      expect(await Directory('${pack.root.path}/$name').exists(), isFalse);
      expect((await pack.active()).id, old);
    }
    await cached.writeAsBytes(legacyBytes);
    final staged = await pack.stage('encoder', migration, pack.offline);
    expect(staged.report.paths, [mapPngPinsPath]);
    expect(
      await packFile(staged.candidate, mapPngPinsPath).readAsBytes(),
      encodeRuntimePngPins(fixture.pins),
    );
    expect(await cached.readAsBytes(), legacyBytes);
    expect((await pack.active()).id, old);
  });

  test('encoder pin derivation names a missing cached source', () async {
    final plan = await readPinnedArtworkPlan(pack.packs);
    final source = plan.sourcesByHash.values.firstWhere(
      (source) => source.png != null,
    );
    await File('${pack.cache.path}/${source.sha256}').delete();
    await expectLater(
      pin_tool.main(['encoder', pack.packs.path, pack.cache.path]),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          allOf(
            contains(source.path),
            contains('previously approved map toolchain'),
          ),
        ),
      ),
    );
    expect((await pack.active()).id, plan.version);
  });
}

class _Fixture {
  _Fixture(
    this.root,
    this.template,
    this.sourceCache,
    this.pins,
    this.drawn,
    this.drawnBytes,
    this.blankHash,
  );

  final Directory root;
  final Directory template;
  final Directory sourceCache;
  final Map<String, RuntimePngPin> pins;
  final Map<String, dynamic> drawn;
  final Uint8List drawnBytes;
  final String blankHash;

  static Future<_Fixture> build(Directory root) async {
    final raw = await materializeFullRaw(Directory('${root.path}/raw'));
    final calibration = await _readObject(packFile(raw, 'calibration.json'));
    final index = await _readObject(packFile(raw, 'sources.json'));
    final records = _rows(index['sources']);
    for (final term in [
      'terms/tarkov-dev-README.md',
      'terms/tarkovbot-creator.html',
    ]) {
      final bytes = utf8.encode('Synthetic terms for $term');
      await packFile(raw, term).writeAsBytes(bytes);
      records.add({'path': term, 'sha256': fixtureSha(bytes)});
    }
    final pngUrls = <String, String>{};
    for (final map in _rows(calibration['maps'])) {
      final families = <String, String>{
        for (final floor in _rows(map['floors']))
          if (floor['sourceTileUrl'] case final String url)
            floor['id'] as String: url,
        for (final dep in _rows(map['rasterDependencies'] ?? []))
          'dependency-${dep['id']}': dep['sourceTileUrl'] as String,
      };
      for (final MapEntry(key: floor, value: url) in families.entries) {
        for (var x = 0; x < 16; x++) {
          for (var y = 0; y < 16; y++) {
            pngUrls[rawTilePath(map['id'] as String, floor, x, y)] = tileUrl(
              url,
              x,
              y,
            );
          }
        }
      }
    }
    final cache = Directory('${root.path}/pinned-sources')..createSync();
    final seen = <String>{};
    final pins = <String, RuntimePngPin>{};
    for (final record in records) {
      final path = record['path'] as String;
      final sha = record['sha256'] as String;
      if (path == 'calibration.json') {
        record['url'] = 'blackgrid:calibration-v1';
      } else if (path.startsWith('tiles/')) {
        record['url'] = pngUrls[path]!;
      } else if (primarySourceUrls[path] case final String url) {
        record['url'] = url;
        if (primarySourceRepositoryRevisions[path] case final String revision) {
          record['repositoryRevision'] = revision;
        }
      }
      if (!seen.add(sha)) continue;
      if (path.startsWith('tiles/') || path.endsWith('.svg')) {
        final data = await packFile(raw, path).readAsBytes();
        if (path.startsWith('tiles/')) pins[sha] = deriveRuntimePng(data).pin;
        await File('${cache.path}/$sha').writeAsBytes(data);
      }
    }
    index['sources'] = records
      ..sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));
    await packFile(raw, 'sources.json').writeAsString(canonicalJson(index));
    final materialized = Directory('${root.path}/materialized');
    final authoring = MapBuildContext.reviewedConfiguration();
    final compiled = await rebuildCandidate(
      await FrozenInputs.open(raw),
      materialized,
      toolchain: fixtureToolchain,
      context: authoring,
    );
    final template = Directory('${root.path}/downloaded');
    await writeDownloadedCandidate(
      materialized,
      template,
      compiled,
      encodeRuntimePngPins(pins),
      fixtureToolchain,
    );
    final drawn = records.firstWhere(
      (row) =>
          row['path'].toString().startsWith('tiles/') &&
          row['path'].toString().endsWith('/0/0.png'),
    );
    final bytes = await packFile(raw, drawn['path'] as String).readAsBytes();
    final blank = pins.keys.singleWhere((key) => key != drawn['sha256']);
    return _Fixture(root, template, cache, pins, drawn, bytes, blank);
  }

  Future<_Pack> open() async {
    final temporary = await root.createTemp('active-');
    addTearDown(() => temporary.delete(recursive: true));
    final packs = Directory('${temporary.path}/packs');
    final cache = Directory('${temporary.path}/cache');
    await copyPack(sourceCache, cache);
    final id = await promoteCandidate(template, packs);
    final pubspec = File('${temporary.path}/pubspec.yaml');
    await pubspec.writeAsString(
      'flutter:\n  assets:\n$mapPackAssetsBegin\n    - assets/maps/versions/$id/manifest.json\n$mapPackAssetsEnd\n',
    );
    return _Pack(temporary, packs, pubspec, cache);
  }

  ReviewedArtwork review(Uint8List bytes) {
    final original = fixtureSha(bytes);
    return ReviewedArtwork.parse({
      'schemaVersion': 1,
      'encoderMigration': false,
      'sources': [
        {
          ...drawn,
          'sha256': original,
          'provenance': 'Reviewed synthetic replacement fixture',
        },
      ],
      'pins': [_pinRow(original, deriveRuntimePng(bytes).pin)],
    });
  }
}

class _Pack {
  _Pack(this.root, this.packs, this.pubspec, this.cache);
  final Directory root;
  final Directory packs;
  final File pubspec;
  final Directory cache;

  PinnedArtworkInputs get offline =>
      PinnedArtworkInputs(directory: cache, cacheOnly: true);
  Future<CommittedGeneration> active() => verifyCommittedGeneration(packs);
  Future<String> check() => checkActive(
    packs,
    toolchain: fixtureToolchain,
    tempParent: root,
    artworkInputs: offline,
  );

  Future<MapPackRefresh> rebuild({
    Map<String, String> toolchain = fixtureToolchain,
    Map<String, List<String>>? order,
    FrozenInputs? metadata,
    VectorEncoder? encode,
    void Function(String)? log,
  }) => refreshActive(
    packs,
    pubspec,
    toolchain: toolchain,
    assetRoot: 'assets/maps',
    candidateParent: root,
    artworkInputs: offline,
    reviewedFloorOrder: order,
    encode: encode,
    metadataInputs: metadata,
    log: log ?? (_) {},
  );

  Future<
    ({
      Directory candidate,
      Map<String, dynamic> manifest,
      PackChangeReport report,
      List<String> diagnostics,
    })
  >
  stage(
    String name,
    ReviewedArtwork review,
    PinnedArtworkInputs artworkInputs,
  ) async => stageArtworkRefresh(
    packs,
    pubspec,
    stage: Directory('${root.path}/$name'),
    toolchain: fixtureToolchain,
    fetch: (_) async => fail('staging unexpectedly fetched non-art evidence'),
    reviewedContext: await MapBuildContext.fromGeneration(await active()),
    review: review,
    artworkInputs: artworkInputs,
  );

  Future<void> expectOnlyControls() async {
    final generation = await active();
    final files = await generation.directory
        .list(recursive: true)
        .where((entity) => entity is File)
        .map(
          (file) => file.path
              .substring(generation.directory.path.length + 1)
              .replaceAll('\\', '/'),
        )
        .toList();
    expect(files, unorderedEquals(['manifest.json', ...downloadedMapControls]));
    final declarations = await pubspec.readAsString();
    expect(declarations, contains('versions/${generation.id}/manifest.json'));
    expect(declarations, isNot(contains('/artwork/')));
  }
}

Future<Map<String, dynamic>> _readObject(File file) async =>
    jsonDecode(await file.readAsString()) as Map<String, dynamic>;
List<Map<String, dynamic>> _rows(Object? values) =>
    (values as List).cast<Map<String, dynamic>>();
Map<String, dynamic> _map(Map<String, dynamic> manifest, String id) =>
    _rows(manifest['maps']).singleWhere((map) => map['id'] == id);
Map<String, dynamic> _outputs(Map<String, dynamic> manifest) => {
  for (final row in _rows(manifest['outputs']))
    row['path'] as String: row['sha256'],
};
Map<String, Object> _pinRow(String original, RuntimePngPin pin) => {
  'original': original,
  'pixels': pin.pixelsSha256,
  'file': pin.fileSha256,
  'length': pin.length,
};
Uint8List _tile(int red) =>
    testRgbaPng(Uint8List(256 * 256 * 4)..setAll(0, [red, 40, 60, 255]));
