import 'dart:convert';
import 'dart:io';

import 'package:targrid/maps/prepared_map.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the shipped vector format contract. Release AOT qualification
/// separately compiles and decodes each vector from the verified source cache.
void main() {
  final active = jsonDecode(
    File('assets/maps/active.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final generation = 'assets/maps/versions/${active['version']}';
  final manifest = jsonDecode(
    File('$generation/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final components = [
    for (final map in manifest['maps'] as List)
      for (final floor in (map as Map)['floors'] as List)
        for (final component
            in ((floor as Map)['artwork'] as Map?)?['components'] as List? ??
                const [])
          component as Map<String, dynamic>,
  ];

  test('the active generation has compiled vectors and a format record', () {
    expect(manifest['vectorsCompiled'], isTrue);
    expect(manifest['vectorCodecFormat'], preparedVectorCodecFormat);
    expect(components, isNotEmpty);
  });

  test('every vector retains exact source, compiler and output pins', () {
    final outputs = <String, String>{
      for (final row in (manifest['outputs'] as List).cast<Map>())
        row['path'] as String: row['sha256'] as String,
    };
    for (final component in components) {
      for (final key in ['sourceSvg', 'compilerSvg', 'path']) {
        expect(
          outputs[component[key]],
          matches(r'^[a-f0-9]{64}$'),
          reason: '${component[key]}',
        );
        expect(File('$generation/${component[key]}').existsSync(), isFalse);
      }
    }
  });
}
