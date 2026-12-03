import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as image;

import 'runtime_artwork_plan.dart' show RuntimePngPin, runtimeArtworkBodyLimit;

const _side = 256;
const _signature = [137, 80, 78, 71, 13, 10, 26, 10];

/// Canonicalizes a PNG already approved by its original file hash.
///
/// Used offline to derive the release's canonical PNG pins.
({Uint8List bytes, RuntimePngPin pin}) deriveRuntimePng(Uint8List original) {
  final pixels = _pixels(original);
  final encoded = _encode(pixels);
  return (
    bytes: encoded,
    pin: (
      pixelsSha256: sha256.convert(pixels).toString(),
      fileSha256: sha256.convert(encoded).toString(),
      length: encoded.length,
    ),
  );
}

/// Reviewed pixels reproduced but the installed encoder differs from the pin.
final class RuntimeCanonicalPngMismatch extends FormatException {
  const RuntimeCanonicalPngMismatch()
    : super('canonical file differs from its release pin');
}

/// Re-encodes a bounded static tile only when its reviewed pixels match.
///
/// The result must also match the release's exact canonical file pin. Throws
/// [FormatException] for a bad image or either mismatch. Run off the UI isolate.
Uint8List canonicalizeRuntimePng(Uint8List received, RuntimePngPin pin) {
  final pixels = _pixels(received);
  if (sha256.convert(pixels).toString() != pin.pixelsSha256) {
    _invalid('pixels differ from the reviewed tile');
  }
  final file = _encode(pixels);
  if (file.length != pin.length ||
      sha256.convert(file).toString() != pin.fileSha256) {
    throw const RuntimeCanonicalPngMismatch();
  }
  return file;
}

Uint8List _pixels(Uint8List file) {
  _checkRaster(file);
  final decoded = image.PngDecoder(maxPixels: _side * _side).decode(file);
  if (decoded == null) _invalid('cannot decode PNG');
  final rgba =
      decoded.format == image.Format.uint8 &&
          decoded.numChannels == 4 &&
          !decoded.hasPalette
      ? decoded
      : decoded.convert(format: image.Format.uint8, numChannels: 4, alpha: 255);
  final pixels = rgba.toUint8List();
  for (var i = 3; i < pixels.length; i += 4) {
    if (pixels[i] == 0) {
      pixels[i - 3] = 0;
      pixels[i - 2] = 0;
      pixels[i - 1] = 0;
    }
  }
  return pixels;
}

Uint8List _encode(Uint8List pixels) =>
    image.PngEncoder(level: 6, filter: image.PngFilter.paeth).encode(
      image.Image.fromBytes(
        width: _side,
        height: _side,
        bytes: pixels.buffer,
        bytesOffset: pixels.offsetInBytes,
        order: image.ChannelOrder.rgba,
      ),
      singleFrame: true,
    );

// The decoder's pixel limit does not reject a trailing inflated scanline.
// Validate the full zlib stream with a counting sink before giving it to the
// image decoder. The sink never stores raster bytes.
void _checkRaster(Uint8List file) {
  if (file.length < 45 || file.length > runtimeArtworkBodyLimit) {
    _invalid('invalid PNG file size');
  }
  for (var i = 0; i < _signature.length; i++) {
    if (file[i] != _signature[i]) _invalid('not a PNG');
  }
  final view = ByteData.sublistView(file);
  if (view.getUint32(8) != 13 ||
      view.getUint32(12) != 0x49484452 ||
      view.getUint32(16) != _side ||
      view.getUint32(20) != _side ||
      file[26] != 0 ||
      file[27] != 0 ||
      file[28] > 1) {
    _invalid('invalid 256×256 PNG header');
  }
  final depth = file[24];
  final color = file[25];
  final bits = switch ((color, depth)) {
    (0 || 3, 1 || 2 || 4 || 8) => depth,
    (2, 8) => 24,
    (4, 8) => 16,
    (6, 8) => 32,
    _ => _invalid('unsupported PNG sample format'),
  };
  final size = _expandedSize(bits, interlaced: file[28] == 1);
  final raster = _RasterLength(size);
  final inflate = ZLibDecoder().startChunkedConversion(raster);
  var offset = 8;
  var chunks = 0;
  var seenData = false;
  var pastData = false;
  var palette = 0;
  var hasTransparency = false;
  while (offset + 12 <= file.length && ++chunks <= 8192) {
    final length = view.getUint32(offset);
    final type = view.getUint32(offset + 4);
    final start = offset + 8;
    final end = start + length;
    if (end + 4 > file.length) _invalid('truncated PNG chunk');
    final crc = getCrc32(Uint8List.sublistView(file, offset + 4, end));
    if (crc != view.getUint32(end)) _invalid('bad PNG checksum');
    switch (type) {
      case 0x49484452: // IHDR
        if (offset != 8) _invalid('duplicate PNG header');
      case 0x504c5445: // PLTE
        if (palette != 0 ||
            seenData ||
            hasTransparency ||
            color == 0 ||
            color == 4 ||
            length == 0 ||
            length % 3 != 0 ||
            length > 768 ||
            (color == 3 && length ~/ 3 > 1 << depth)) {
          _invalid('invalid PNG palette');
        }
        palette = length ~/ 3;
      case 0x74524e53: // tRNS
        if (hasTransparency ||
            seenData ||
            !switch (color) {
              0 => length == 2,
              2 => length == 6,
              3 => length > 0 && length <= palette,
              _ => false,
            }) {
          _invalid('invalid PNG transparency');
        }
        hasTransparency = true;
      case 0x49444154: // IDAT
        if (pastData || (color == 3 && palette == 0)) {
          _invalid('invalid PNG data order');
        }
        inflate.addSlice(file, start, end, false);
        seenData = true;
      case 0x49454e44: // IEND
        if (length != 0 || !seenData || end + 4 != file.length) {
          _invalid('invalid PNG end');
        }
        inflate.close();
        if (raster.remaining != 0) _invalid('short PNG raster');
        return;
      case 0x6163544c || 0x6663544c || 0x66644154: // acTL, fcTL, fdAT
        _invalid('animated PNG');
      default:
        if (file[offset + 4] & 0x20 == 0) {
          _invalid('unknown critical PNG chunk');
        }
        if (seenData) pastData = true;
    }
    offset = end + 4;
  }
  _invalid('missing PNG end');
}

int _expandedSize(int bits, {required bool interlaced}) {
  int rows(int width, int height) => ((width * bits + 7) ~/ 8 + 1) * height;
  if (!interlaced) return rows(_side, _side);
  return rows(32, 32) +
      rows(32, 32) +
      rows(64, 32) +
      rows(64, 64) +
      rows(128, 64) +
      rows(128, 128) +
      rows(256, 128);
}

class _RasterLength extends ByteConversionSink {
  _RasterLength(this.remaining);

  int remaining;

  @override
  void add(List<int> chunk) {
    remaining -= chunk.length;
    if (remaining < 0) _invalid('PNG raster exceeds its scanline length');
  }

  @override
  void close() {}
}

Never _invalid(String message) =>
    throw FormatException('Tile rejected: $message');
