import 'dart:convert';
import 'dart:io';

import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:test/test.dart';

void main() {
  late RuntimeArtworkPlan plan;
  late Directory generation;
  late int manifestLength;

  setUpAll(() async {
    final pointer = jsonDecode(
      await File('assets/maps/active.json').readAsString(),
    ) as Map<String, dynamic>;
    generation = Directory('assets/maps/versions/${pointer['version']}');
    manifestLength = await File('${generation.path}/manifest.json').length();
    plan = await RuntimeArtworkPlan.load((path) => File(path).readAsBytes());
  });

  test('projects only the reviewed artwork closure for all thirteen maps', () {
    expect(plan.maps, hasLength(13));
    expect(plan.maps.keys, containsAll(['thelab', 'icebreaker', 'labyrinth']));
    expect(plan.sourcesByHash, hasLength(1186));
    expect(plan.maps.values.expand((map) => map.sources.keys).length, 7434);
    expect(
      plan.maps['groundzero']!.outputs.keys,
      containsAll([
        'artwork/groundzero/Ground_Level.vec',
        'evidence/tile-alpha/65d9b3b64a77c00aec4c582fb2577b101010d970923a129e9760c1edbefe2ea8.png',
      ]),
    );
    expect(
      plan.sourcesByHash.values.where((source) => source.path.endsWith('.svg')),
      hasLength(10),
    );
    expect(
      plan.sourcesByHash.values.every(
        (source) =>
            source.path.endsWith('.svg') || source.path.startsWith('tiles/'),
      ),
      isTrue,
    );
  });

  test('uses the pinned GitHub revision including for Interchange', () {
    final source =
        plan.maps['interchange']!.sources['interchange/Interchange.svg']!;
    expect(
      source.uri,
      Uri.parse(
        'https://raw.githubusercontent.com/the-hideout/tarkov-dev-svg-maps/'
        '5a8b6115d1c0cf56f2ebaac1a96fa5ae3074d178/Interchange.svg',
      ),
    );
  });

  test(
    'binds original and canonical representations of transparent witnesses',
    () {
      const old =
          '65d9b3b64a77c00aec4c582fb2577b101010d970923a129e9760c1edbefe2ea8';
      const other =
          '765fe449eb579e331a288fb5183ef2b2bb8ac2e8cd21032b2914140bf0ff0351';
      final first = plan.sourcesByHash[old]!.png!;
      final second = plan.sourcesByHash[other]!.png!;
      expect(first.pixelsSha256, second.pixelsSha256);
      expect(first.fileSha256, second.fileSha256);
      expect(first.fileSha256, isNot(old));
      expect(first.length, greaterThan(0));
      final output =
          plan.maps['groundzero']!.outputs['evidence/tile-alpha/$old.png']!;
      expect(output.originalSha256, old);
      expect(output.png!.fileSha256, first.fileSha256);
    },
  );

  test(
    'committed artwork fits source and disk bounds with either representation',
    () async {
      expect(manifestLength, lessThanOrEqualTo(runtimeArtworkManifestLimit));
      final sizesByHash = <String, int>{};
      var worstOutputSet = 0;
      for (final map in plan.maps.values) {
        var largestMapBytes = jsonEncode(map.record).length * 4;
        for (final MapEntry(key: path, value: output) in map.outputs.entries) {
          final exact = await File('${generation.path}/$path').length();
          final canonical = output.png?.length ?? exact;
          largestMapBytes +=
              (exact > canonical ? exact : canonical) +
              4 * (path.length + 4 * 64 + 64);
          if (output.png != null) sizesByHash[output.originalSha256] = exact;
        }
        expect(
          largestMapBytes,
          lessThanOrEqualTo(runtimeArtworkRunLimit),
          reason: map.id,
        );
        worstOutputSet += largestMapBytes;
      }
      expect(worstOutputSet, lessThanOrEqualTo(runtimeArtworkRunLimit));
      var worstSources = 0;
      for (final source in plan.sourcesByHash.values) {
        final exact = source.png == null
            ? await File('${generation.path}/evidence/${source.path}').length()
            : sizesByHash[source.sha256]!;
        final canonical = source.png?.length ?? exact;
        final worst = exact > canonical ? exact : canonical;
        expect(
          worst,
          lessThanOrEqualTo(runtimeArtworkBodyLimit),
          reason: source.path,
        );
        worstSources += worst;
      }
      expect(worstSources, lessThanOrEqualTo(runtimeArtworkRunLimit));
    },
  );
}
