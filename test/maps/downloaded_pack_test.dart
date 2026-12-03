import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

import '../../tool/maps/pack.dart';

const _controls = [
  'NOTICE.txt',
  'evidence/calibration.json',
  'evidence/markers/maps.json',
  'evidence/markers/maps_en.json',
  'evidence/metadata/maps.json',
  'evidence/quests/tasks.json',
  'evidence/quests/tasks_en.json',
  'evidence/quests/traders.json',
  'evidence/quests/traders_en.json',
  'evidence/sources.json',
  'evidence/terms/svg-maps-LICENSE.md',
  'evidence/terms/svg-maps-README.md',
  'evidence/terms/tarkov-dev-README.md',
  'evidence/terms/tarkov-dev-software-LICENSE.txt',
  'evidence/terms/tarkovbot-creator.html',
  'runtime-png-pins.json',
];

void main() {
  late Directory packs;
  late Directory generation;
  const artPath = 'artwork/woods/base.vec';
  const pinsPath = 'runtime-png-pins.json';
  const art = 'reviewed vector bytes';
  final artHash = sha256.convert(utf8.encode(art)).toString();
  File file(Directory directory, String path) =>
      File('${directory.path}/$path');
  void put(Directory directory, String path, String content) {
    file(directory, path)
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  setUp(() async {
    packs = await Directory.systemTemp.createTemp('targrid-downloaded-pack-');
    addTearDown(() => packs.delete(recursive: true));
    final manifest = jsonEncode({
      'schemaVersion': 1,
      'preparationVersion': 5,
      'artworkStorage': 'downloaded',
      'vectorsCompiled': true,
      'vectorCodecFormat': 1,
      'outputs': [
        for (final path in (_controls.toList()..sort()))
          {
            'path': path,
            'sha256': sha256.convert(utf8.encode(path)).toString(),
          },
        {'path': artPath, 'sha256': artHash},
      ],
    });
    final id = sha256.convert(utf8.encode(manifest)).toString();
    generation = Directory('${packs.path}/versions/$id');
    for (final path in _controls) {
      put(generation, path, path);
    }
    put(generation, 'manifest.json', manifest);
    put(
      packs,
      'active.json',
      jsonEncode({
        'schemaVersion': 1,
        'version': id,
        'manifest': 'versions/$id/manifest.json',
      }),
    );
  });

  test(
    'accepts a metadata-only active generation with a complete output oracle',
    () async {
      final result = await verifyCommittedGeneration(packs);
      expect(
        result.manifest['outputs'],
        contains(equals({'path': artPath, 'sha256': artHash})),
      );
      expect(await file(generation, artPath).exists(), isFalse);
    },
  );

  test('rejects extraneous files and a missing or unbound pin table', () async {
    put(generation, artPath, art);
    await expectLater(
      verifyCommittedGeneration(packs),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(artPath),
        ),
      ),
    );
    await file(generation, artPath).delete();
    put(generation, pinsPath, 'different');
    await expectLater(
      verifyCommittedGeneration(packs),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(pinsPath),
        ),
      ),
    );
  });
}
