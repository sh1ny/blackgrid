import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:crypto/crypto.dart';
import 'package:targrid/maps/runtime_artwork_png.dart';
import 'package:test/test.dart';

import 'support/runtime_artwork_fixture.dart' show testRgbaPng;

void main() {
  final original = _png(red: 0, alpha: 0);
  final canonical = deriveRuntimePng(original);

  test('admits a distinct encoding only when canonical pixels match', () {
    final transparentNoise = _png(red: 129, alpha: 0);
    expect(transparentNoise, isNot(original));
    final admitted = canonicalizeRuntimePng(transparentNoise, canonical.pin);
    expect(admitted, canonical.bytes);
    expect(sha256.convert(admitted).toString(), canonical.pin.fileSha256);
    expect(
      () => canonicalizeRuntimePng(_png(red: 0, alpha: 1), canonical.pin),
      throwsFormatException,
    );
  });

  test('refuses different RGB at nonzero alpha', () {
    final visible = deriveRuntimePng(_png(red: 1, alpha: 17));
    expect(
      () => canonicalizeRuntimePng(_png(red: 2, alpha: 17), visible.pin),
      throwsFormatException,
    );
  });

  test('admits a packed indexed PNG with transparency', () {
    final pixels = _solid([90, 23, 199, 127])..setAll(0, [0, 0, 0, 0]);
    _expectCanonical('indexed', pixels);
  });

  test('admits a grayscale PNG with a transparent sample', () {
    final pixels = _solid([85, 85, 85, 255])..setAll(0, [0, 0, 0, 0]);
    _expectCanonical('gray', pixels);
  });

  test('admits an Adam7 PNG matching the reviewed pixels', () {
    final pixels = _solid([42, 71, 17, 255])
      ..setAll((2 * 256 + 1) * 4, [0, 0, 0, 0])
      ..setAll((256 * 256 - 1) * 4, [11, 108, 17, 127]);
    _expectCanonical('adam7', pixels);
  });

  test('refuses unsupported or malformed PNGs before admission', () {
    for (final (label, sample) in [
      ('non-PNG', Uint8List.fromList(utf8.encode('not a PNG'))),
      ('wrong width', _png(red: 0, alpha: 0, width: 257)),
      ('animation', _png(red: 0, alpha: 0, animated: true)),
      ('16-bit data', _png(red: 0, alpha: 0, depth: 16)),
      ('excess inflated data', _png(red: 0, alpha: 0, extra: 1)),
      ('truncated file', original.sublist(0, original.length - 1)),
    ]) {
      expect(
        () => canonicalizeRuntimePng(sample, canonical.pin),
        throwsFormatException,
        reason: label,
      );
    }
  });
}

Uint8List _solid(List<int> pixel) {
  final rgba = Uint8List(256 * 256 * 4);
  for (var index = 0; index < rgba.length; index += 4) {
    rgba.setAll(index, pixel);
  }
  return rgba;
}

void _expectCanonical(String fixture, Uint8List pixels) {
  final reviewed = deriveRuntimePng(testRgbaPng(pixels));
  // Packed fixtures use hand-built scanlines; ImageMagick wrote the Adam7 file.
  // Pillow independently decoded each fixture to the expected RGBA samples.
  final alternate = File('test/fixtures/maps/runtime_artwork/$fixture.png')
      .readAsBytesSync();
  expect(canonicalizeRuntimePng(alternate, reviewed.pin), reviewed.bytes);
}

Uint8List _png({
  required int red,
  required int alpha,
  int width = 256,
  bool animated = false,
  int depth = 8,
  int extra = 0,
}) {
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, 256)
    ..setUint8(8, depth)
    ..setUint8(9, 6);
  final output = BytesBuilder(copy: false)
    ..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String name, List<int> data) {
    final type = ascii.encode(name);
    output
      ..add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List())
      ..add(type)
      ..add(data)
      ..add(
        (ByteData(
          4,
        )..setUint32(0, getCrc32(data, getCrc32(type)))).buffer.asUint8List(),
      );
  }

  final stride = 1 + width * (depth ~/ 8) * 4;
  final scanlines = Uint8List(stride * 256 + extra);
  scanlines[1] = red;
  scanlines[depth == 8 ? 4 : 2] = depth == 8 ? alpha : 1;
  chunk('IHDR', header.buffer.asUint8List());
  if (animated) chunk('acTL', [0, 0, 0, 1, 0, 0, 0, 0]);
  chunk('IDAT', ZLibEncoder(level: 1).convert(scanlines));
  chunk('IEND', const []);
  return output.takeBytes();
}
