import 'dart:io';

import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_prepare.dart';
import 'package:test/test.dart';

void main() {
  late RuntimeArtworkPlan plan;
  late RuntimeArtworkMap map;
  late Map<String, String> correctOutputs;

  setUpAll(() async {
    plan = await RuntimeArtworkPlan.load((path) => File(path).readAsBytes());
    map = plan.maps['groundzero']!;
    correctOutputs = {
      for (final entry in map.outputs.entries)
        entry.key: entry.value.originalSha256,
    };
  });

  void verify(
    Map<String, String> outputs, {
    Map<String, String> canonicalSources = const {},
    int? vectorFormat,
    Map<String, dynamic>? scene,
  }) => verifyRuntimeArtworkCandidate(
    map,
    scene: scene ?? map.record,
    outputs: outputs,
    canonicalSources: canonicalSources,
    vectorFormat: vectorFormat ?? plan.vectorFormat,
  );

  test(
    'refuses incomplete or corrupted output and a mismatched scene or codec',
    () {
      final vec = correctOutputs.keys.firstWhere(
        (path) => path.endsWith('.vec'),
      );
      expect(
        () => verify({...correctOutputs}..remove(vec)),
        throwsFormatException,
      );
      expect(
        () => verify({...correctOutputs, vec: 'unverified'}),
        throwsFormatException,
      );
      expect(
        () => verify({...correctOutputs, 'artwork/extra.png': 'unverified'}),
        throwsFormatException,
      );
      expect(
        () => verify(correctOutputs, vectorFormat: 2),
        throwsFormatException,
      );
      expect(
        () =>
            verify(correctOutputs, scene: {...map.record, 'displayCrop': null}),
        throwsFormatException,
      );
    },
  );

  test('requires a canonical output exactly where the input used that representation', () {
    final path = map.outputs.keys.firstWhere(
      (path) => path.startsWith('evidence/tile-alpha/'),
    );
    final output = map.outputs[path]!;
    final canonical = output.png!.fileSha256;
    final hashes = {...correctOutputs, path: canonical};
    expect(() => verify(hashes), throwsFormatException);
    final canonicalSources = {output.originalSha256: canonical};
    expect(
      () => verify(correctOutputs, canonicalSources: canonicalSources),
      throwsFormatException,
    );
    verify(hashes, canonicalSources: canonicalSources);
  });

  test(
    'the disposable worker reproduces an actual map from its pinned source',
    () async {
      final chosen = plan.maps['interchange']!;
      final root = await Directory.systemTemp.createTemp('targrid-map-worker-');
      addTearDown(() => root.delete(recursive: true));
      final cache = await Directory('${root.path}/sources').create();
      final stage = await Directory('${root.path}/staging').create();
      final source = chosen.sources.values.single;
      await File('assets/maps/versions/${plan.version}/evidence/${source.path}')
          .copy('${cache.path}/${source.sha256}');
      final job = RuntimeArtworkPreparation(
        map: chosen,
        metadata: plan.metadata,
        cache: cache,
        stage: stage,
        vectorFormat: plan.vectorFormat,
      );
      final result = await job.result;
      expect(result.outputs, {
        for (final entry in chosen.outputs.entries)
          entry.key: entry.value.originalSha256,
      });
      expect(result.canonicalSources, isEmpty);
      for (final path in result.outputs.keys) {
        expect(
          await File('${stage.path}/$path').exists(),
          isTrue,
          reason: path,
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
