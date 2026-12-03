import 'dart:io';
import 'dart:typed_data';

import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_prepare.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';
import 'package:test/test.dart';

import 'support/runtime_artwork_fixture.dart';

void main() {
  late RuntimeArtworkPlan plan;
  late RuntimeArtworkMap map;
  late Map<Uri, Uint8List> originals;
  late Map<String, String> correctOutputs;

  setUpAll(() async {
    final fixture = await syntheticArtwork();
    plan = fixture.plan;
    originals = fixture.originals;
    map = plan.maps['factory']!;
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
    final map = plan.maps['customs']!;
    final correctOutputs = {
      for (final entry in map.outputs.entries)
        entry.key: entry.value.originalSha256,
    };
    void verify(
      Map<String, String> outputs, {
      Map<String, String> canonicalSources = const {},
    }) => verifyRuntimeArtworkCandidate(
      map,
      scene: map.record,
      outputs: outputs,
      canonicalSources: canonicalSources,
      vectorFormat: plan.vectorFormat,
    );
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

  test('the disposable worker reproduces exact and canonical artwork from pinned sources', () async {
    final chosen = plan.maps['customs']!;
    final root = await Directory.systemTemp.createTemp('targrid-map-worker-');
    addTearDown(() => root.delete(recursive: true));
    final cache = await Directory('${root.path}/sources').create();
    final stage = await Directory('${root.path}/staging').create();
    final substitutions = <String, String>{};
    for (final source in {
      for (final source in chosen.sources.values) source.sha256: source,
    }.values) {
      final original = originals[source.uri]!;
      final canonical = deriveRuntimePng(original);
      final useCanonical = source.path.endsWith('/0/0.png');
      if (useCanonical) substitutions[source.sha256] = canonical.pin.fileSha256;
      await File('${cache.path}/${source.sha256}')
          .writeAsBytes(useCanonical ? canonical.bytes : original);
    }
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
        entry.key:
            substitutions[entry.value.originalSha256] ??
            entry.value.originalSha256,
    });
    expect(result.canonicalSources, substitutions);
    for (final path in result.outputs.keys) {
      expect(await File('${stage.path}/$path').exists(), isTrue, reason: path);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
