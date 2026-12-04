import 'dart:typed_data';

import 'package:targrid/maps/runtime_artwork_png.dart';
import 'package:test/test.dart';

import '../../tool/maps/reviewed_artwork.dart';
import 'support/runtime_artwork_fixture.dart';

const _path = 'tiles/customs/Base/4/0/0.png';
const _url = 'https://assets.tarkov.dev/$_path';

Map<String, dynamic> _index(String path, String hash, {String url = _url}) => {
  'path': path,
  'url': url,
  'sha256': hash,
  'provenance': 'Owner reviewed exact originals',
};

void main() {
  final original = testRgbaPng(
    Uint8List(256 * 256 * 4)..setAll(0, [1, 2, 3, 255]),
  );
  final baselineHash = fixtureSha(original);
  final baseline = deriveRuntimePng(original).pin;
  final replacement = testRgbaPng(
    Uint8List(256 * 256 * 4)..setAll(0, [1, 2, 4, 255]),
  );
  final replacementHash = fixtureSha(replacement);
  final newPin = deriveRuntimePng(replacement).pin;

  test('only an explicitly reviewed replacement changes a tile and its pinned pixels', () {
    final reviewed = ReviewedArtwork.parse({
      'schemaVersion': 1,
      'encoderMigration': false,
      'sources': [_index(_path, replacementHash)],
      'pins': [
        {
          'original': replacementHash,
          'pixels': newPin.pixelsSha256,
          'file': newPin.fileSha256,
          'length': newPin.length,
        },
      ],
    });
    final active = {_path: _index(_path, baselineHash)};
    final current = {baselineHash: baseline};
    final staged = selectReviewedTiles(
      {_path: _url},
      active,
      current,
      reviewed,
    );
    expect(staged.sources[_path]!.sha256, replacementHash);
    expect(staged.pins, {replacementHash: newPin});
    expect(active[_path]!['sha256'], baselineHash);
    expect(current, {baselineHash: baseline});
  });

  test('fails closed if a calibration requests a missing or different reviewed carrier', () {
    final active = {_path: _index(_path, baselineHash)};
    final current = {baselineHash: baseline};
    for (final (path, url) in [
      (
        'tiles/customs/Base/4/0/1.png',
        'https://assets.tarkov.dev/tiles/customs/Base/4/0/1.png',
      ),
      (_path, 'https://assets.tarkov.dev/a-different-tile.png'),
    ]) {
      expect(
        () => selectReviewedTiles({path: url}, active, current, null),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains(path),
          ),
        ),
      );
    }
  });

  test('an encoder-only review cannot substitute new pixel pins', () {
    final forged = ReviewedArtwork.parse({
      'schemaVersion': 1,
      'encoderMigration': true,
      'sources': [],
      'pins': [
        {
          'original': baselineHash,
          'pixels': newPin.pixelsSha256,
          'file': newPin.fileSha256,
          'length': newPin.length,
        },
      ],
    });
    expect(
      () => selectReviewedTiles(
        {_path: _url},
        {_path: _index(_path, baselineHash)},
        {baselineHash: baseline},
        forged,
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(baselineHash),
        ),
      ),
    );
  });
}
