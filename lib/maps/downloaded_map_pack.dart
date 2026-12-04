/// Manifest field distinguishing a downloaded-art pack from a raw candidate.
const mapArtworkStorageKey = 'artworkStorage';

/// The only release artwork storage policy.
const mapArtworkDownloaded = 'downloaded';

/// Generation-relative path of the bound canonical PNG pin table.
const mapPngPinsPath = 'runtime-png-pins.json';

/// Files carried by every downloaded-art generation, excluding its manifest.
const downloadedMapControls = <String>{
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
  mapPngPinsPath,
};

final _sha256 = RegExp(r'^[a-f0-9]{64}$');

/// Returns the exact control inventory and verifies its presence in [rows].
///
/// Artwork rows remain part of the output oracle, but cannot add carried files.
List<Map<String, String>> downloadedMapControlRows(Object? rows) {
  if (rows is! List) throw const FormatException('Missing map output oracle');
  final paths = <String>{};
  final controls = <Map<String, String>>[];
  for (final row in rows) {
    if (row case {'path': final String path, 'sha256': final String hash}
        when _sha256.hasMatch(hash) && paths.add(path)) {
      if (downloadedMapControls.contains(path)) {
        controls.add({'path': path, 'sha256': hash});
      } else if (!(path.startsWith('artwork/') ||
          path.startsWith('evidence/tile-alpha/') ||
          (path.startsWith('evidence/') && path.endsWith('.svg')))) {
        throw FormatException('Unexpected map output $path');
      }
    } else {
      throw FormatException('Invalid map output: $row');
    }
  }
  final missing = downloadedMapControls.difference(paths);
  if (missing.isNotEmpty) {
    throw FormatException('Missing map control ${missing.first}');
  }
  return controls;
}
