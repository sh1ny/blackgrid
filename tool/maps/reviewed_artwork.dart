import 'dart:convert';
import 'dart:typed_data';

import 'package:targrid/maps/live_map_normalizer.dart' show canonicalJson;
import 'package:targrid/maps/runtime_artwork_plan.dart';

/// Authored approvals for source changes. The stage is never their authority.
class ReviewedArtwork {
  ReviewedArtwork._(this.records, this.pins, this.encoderMigration);

  /// Explicitly approved raster source records, indexed by tile path.
  final Map<String, Map<String, dynamic>> records;

  /// Explicitly approved canonical pins, indexed by original hash.
  final Map<String, RuntimePngPin> pins;

  /// File-pin-only migration; the prior original and pixel pins must stand.
  final bool encoderMigration;

  /// Parses the separately reviewed document before any source is requested.
  factory ReviewedArtwork.parse(Object? raw) {
    if (raw is! Map<String, dynamic> ||
        raw['schemaVersion'] != 1 ||
        raw['sources'] is! List ||
        raw['encoderMigration'] is! bool) {
      throw const FormatException('Invalid reviewed artwork source document');
    }
    final isMigration = raw['encoderMigration'] as bool;
    final pins = parseRuntimePngPins(raw);
    final records = <String, Map<String, dynamic>>{};
    for (final record in raw['sources'] as List) {
      if (record is! Map<String, dynamic> ||
          record['path'] is! String ||
          !(record['path'] as String).startsWith('tiles/') ||
          record['provenance'] is! String ||
          (record['provenance'] as String).trim().isEmpty ||
          records.containsKey(record['path'])) {
        throw FormatException('Invalid reviewed artwork source: $record');
      }
      if (isMigration) {
        throw const FormatException(
          'Encoder migration cannot replace artwork originals',
        );
      }
      final source = RuntimeArtworkSource.fromRecord(
        record,
        tile: true,
        png: pins[record['sha256']],
      );
      records[source.path] = record;
    }
    if (pins.isEmpty || (!isMigration && records.isEmpty)) {
      throw const FormatException(
        'The reviewed artwork document approves no changes',
      );
    }
    return ReviewedArtwork._(Map.unmodifiable(records), pins, isMigration);
  }
}

/// Resolves only the tile paths demanded by reviewed calibration.
///
/// The returned source records keep the approved original identity even when
/// the cache supplies canonical bytes. Unknown review rows fail before HTTP.
({
  Map<String, Map<String, dynamic>> records,
  Map<String, RuntimeArtworkSource> sources,
  Map<String, RuntimePngPin> pins,
})
selectReviewedTiles(
  Map<String, String> requiredUrls,
  Map<String, Map<String, dynamic>> active,
  Map<String, RuntimePngPin> activePins,
  ReviewedArtwork? review,
) {
  final remainingRecords = {...?review?.records};
  final requestedPins = review?.pins ?? const <String, RuntimePngPin>{};
  final remainingPins = requestedPins.keys.toSet();
  final migration = review?.encoderMigration == true;
  final records = <String, Map<String, dynamic>>{};
  final sources = <String, RuntimeArtworkSource>{};
  final pins = <String, RuntimePngPin>{};
  for (final MapEntry(key: path, value: url) in requiredUrls.entries) {
    final replacement = remainingRecords.remove(path);
    final record = replacement ?? active[path];
    if (record == null || record['url'] != url) {
      throw FormatException('No reviewed raster source for $path at $url');
    }
    final original = record['sha256'];
    final old = activePins[original];
    final fresh = replacement != null || migration
        ? requestedPins[original]
        : null;
    if (fresh != null) {
      remainingPins.remove(original);
      if (migration
          ? old?.pixelsSha256 != fresh.pixelsSha256
          : old != null && old != fresh) {
        throw FormatException(
          'Review must preserve the approved pin for $path ($original)',
        );
      }
    }
    final pin = fresh ?? old;
    final source = RuntimeArtworkSource.fromRecord(
      record,
      tile: true,
      png: pin,
    );
    sources[path] = source;
    records[path] = record;
    pins[source.sha256] = pin!;
  }
  if (remainingRecords.isNotEmpty || remainingPins.isNotEmpty) {
    throw FormatException(
      'Reviewed raster source or pin not used: '
      '${[...remainingRecords.keys, ...remainingPins].first}',
    );
  }
  return (records: records, sources: sources, pins: pins);
}

/// Serializes a generation's canonical pin table independently of fetch order.
Uint8List encodeRuntimePngPins(Map<String, RuntimePngPin> pins) => utf8.encode(
  canonicalJson({
    'schemaVersion': 1,
    'pins': [
      for (final original in pins.keys.toList()..sort())
        {
          'original': original,
          'pixels': pins[original]!.pixelsSha256,
          'file': pins[original]!.fileSha256,
          'length': pins[original]!.length,
        },
    ],
  }),
);
