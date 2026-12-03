import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:targrid/maps/downloaded_map_pack.dart'
    show downloadedMapControls;

import '../../../tool/app_icon/ico.dart';
import '../../../tool/vision/check_bundle.dart';
import '../../support/pe_builder.dart';

const _opencvUrl = 'https://example.test/opencv-4.13.0.zip';
const _nupkgUrl = 'https://example.test/Tesseract/5.2.0';
const _modelUrl = 'https://example.test/eng.traineddata';
const _markerGray = 'data/vision/marker/inspection_marker.gray';
const _markerJson = 'data/vision/marker/inspection_marker.json';
const _firGray = 'data/vision/fir/inspection_fir.gray';
const _firJson = 'data/vision/fir/inspection_fir.json';
const _markerSetDir = 'assets/map_markers';
const _bundledMarkerDir = 'data/flutter_assets/assets/map_markers';
const _markerStep = 'map-marker-icons';
const _iconStep = 'app-icon';
const _mapStep = 'downloaded-map-artwork';
const _bundledMaps = 'data/flutter_assets/assets/maps';
const _bundledLogo = 'data/flutter_assets/assets/app_icon/app_icon.vec';
const _flutterDefaultIco =
    'test/fixtures/app_icon/flutter_default_app_icon.ico';

/// A valid ten-size ICO built from small synthetic rasters.
Uint8List _tenSizeIco() => encodeIco({
  for (final size in icoRequiredSizes)
    size: Uint8List.fromList([
      for (var i = 0; i < size * size * 4; i++) (i * 7 + size) & 0xFF,
    ]),
});

/// Small synthetic stand-in for the compiled logo; only its bytes matter.
final _logoBytes = Uint8List.fromList([for (var i = 0; i < 64; i++) i * 3]);

typedef _GroupEntry = ({
  int width,
  int height,
  int bitCount,
  int planes,
  int size,
  int id,
});

_GroupEntry _groupEntry(IcoImage image, int id) => (
  width: image.width,
  height: image.height,
  bitCount: image.bitCount,
  planes: image.planes,
  size: image.bytes.length,
  id: id,
);

/// An executable whose icon group holds [images], resource ids 1 to n.
Uint8List _exeWithImages(
  List<IcoImage> images, [
  List<String> imports = const [],
]) => PeBuilder(
  imports: imports,
  iconGroup: PeBuilder.iconGroupDir([
    for (var i = 0; i < images.length; i++) _groupEntry(images[i], i + 1),
  ]),
  iconImages: {for (var i = 0; i < images.length; i++) i + 1: images[i].bytes},
).build();

List<IcoImage> _imagesOf(Uint8List ico) => (parseIco(ico) as IcoParsed).images;
const _screenshotSha =
    '4c46ea322d14fb28285a79c4fe74b46c37f28f5cd2138858ff6a8a5dcc0d3eb3';

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

/// A synthetic bundle plus the lock and notices that describe it.
class _Fixture {
  _Fixture() : root = Directory.systemTemp.createTempSync('bundle_check_') {
    bundle = Directory('${root.path}/bundle')..createSync();
    final vcVersion = [14, 51, 36247, 0];
    iconPath = '${root.path}/app_icon.ico';
    File(iconPath).writeAsBytesSync(_tenSizeIco());
    writeExe(_imagesOf(File(iconPath).readAsBytesSync()));
    logoPath = '${root.path}/app_icon.vec';
    File(logoPath).writeAsBytesSync(_logoBytes);
    write(_bundledLogo, _logoBytes);
    write('flutter_windows.dll', _pe(['KERNEL32.dll']));
    write('sqlite3.dll', _pe(['KERNEL32.dll']));
    write('blackgrid_panel_ocr.dll', _pe(['KERNEL32.dll', 'VCRUNTIME140.dll']));
    write(
      'blackgrid_capture.dll',
      _pe(['KERNEL32.dll', 'USER32.dll', 'GDI32.dll']),
    );
    write(
      'blackgrid_vision.dll',
      _pe(['KERNEL32.dll', 'api-ms-win-crt-runtime-l1-1-0.dll']),
    );
    write(
      'tesseract50.dll',
      _pe(['KERNEL32.dll', 'leptonica-1.82.0.dll', 'VCRUNTIME140_1.dll']),
    );
    write('leptonica-1.82.0.dll', _pe(['KERNEL32.dll']));
    for (final n in [
      'msvcp140.dll',
      'vcruntime140.dll',
      'vcruntime140_1.dll',
    ]) {
      write(n, _pe(['KERNEL32.dll'], vcVersion));
    }
    write('data/vision/tessdata/eng.traineddata', utf8.encode('model-bytes'));
    write('data/vision/self_check/title.gray', [1, 2, 3]);
    write('data/vision/self_check/title.json', utf8.encode('{}'));
    write(_markerGray, [for (var i = 0; i < 784; i++) i % 251]);
    write(
      _markerJson,
      utf8.encode(
        jsonEncode({
          'format': 1,
          'width': 28,
          'height': 28,
          'sourceSha256': _screenshotSha,
          'sourceWidth': 1920,
          'sourceHeight': 1080,
          'footprint': 16,
          'origin': {'x': 4, 'y': 6},
          'recipe': 'inspection-marker-v1',
        }),
      ),
    );
    write(_firGray, [for (var i = 0; i < 784; i++) (i * 3) % 251]);
    write(
      _firJson,
      utf8.encode(
        jsonEncode({
          'format': 1,
          'width': 28,
          'height': 28,
          'stride': 28,
          'sourceSha256': _screenshotSha,
          'sourceWidth': 3440,
          'sourceHeight': 1440,
          'client': {'width': 3440, 'height': 1440},
          'crop': {'x': 1199, 'y': 732, 'width': 28, 'height': 28},
          'grayscale': 'opencv-bgr2gray-fixed-point',
          'recipe': 'inspection-fir-v1',
        }),
      ),
    );
    write(
      'blackgrid_panel_ocr.dll.sha256',
      utf8.encode(_sha(read('blackgrid_panel_ocr.dll'))),
    );
    write(
      'blackgrid_capture.dll.sha256',
      utf8.encode(_sha(read('blackgrid_capture.dll'))),
    );
    writeManifest();
    writeLockAndNotices();
    copyMarkerSet();
    final controls = {
      for (final path in downloadedMapControls)
        path: utf8.encode('control: $path'),
    };
    final manifest = utf8.encode(
      jsonEncode({
        'schemaVersion': 1,
        'preparationVersion': 5,
        'artworkStorage': 'downloaded',
        'vectorsCompiled': true,
        'vectorCodecFormat': 1,
        'outputs': [
          for (final entry in controls.entries)
            {'path': entry.key, 'sha256': _sha(entry.value)},
          {
            'path': 'artwork/woods/base.vec',
            'sha256': _sha([1, 2, 3]),
          },
        ],
      }),
    );
    final generation = 'versions/${_sha(manifest)}';
    mapPacks = Directory('${root.path}/map-plan');
    final files = {
      'active.json': utf8.encode(
        jsonEncode({
          'version': _sha(manifest),
          'schemaVersion': 1,
          'manifest': '$generation/manifest.json',
        }),
      ),
      '$generation/manifest.json': manifest,
      for (final entry in controls.entries)
        '$generation/${entry.key}': entry.value,
    };
    for (final entry in files.entries) {
      File('${mapPacks.path}/${entry.key}')
        ..createSync(recursive: true)
        ..writeAsBytesSync(entry.value);
      write('$_bundledMaps/${entry.key}', entry.value);
    }
  }

  late final Directory mapPacks;

  /// Copies the committed manifest and compiled icons into the bundle.
  void copyMarkerSet() {
    write(
      '$_bundledMarkerDir/manifest.json',
      File('$_markerSetDir/manifest.json').readAsBytesSync(),
    );
    for (final f in Directory('$_markerSetDir/compiled').listSync()) {
      if (f is! File) continue;
      write(
        '$_bundledMarkerDir/compiled/${f.uri.pathSegments.last}',
        f.readAsBytesSync(),
      );
    }
  }

  /// Copies the committed manifest and SVGs (no compiled icons) to a temp set.
  String copyRepoSet(String name) {
    final dir = Directory('${root.path}/$name')..createSync();
    for (final f in Directory(_markerSetDir).listSync().whereType<File>()) {
      f.copySync('${dir.path}/${f.uri.pathSegments.last}');
    }
    return '${dir.path}/manifest.json';
  }

  /// Writes `targrid.exe` with [images] as its icon group.
  void writeExe(List<IcoImage> images) => write(
    'targrid.exe',
    _exeWithImages(images, ['KERNEL32.dll', 'MSVCP140.dll']),
  );

  final Directory root;
  late final String iconPath;
  late final String logoPath;
  late final Directory bundle;
  late final String lockPath = '${root.path}/lock.json';
  late final String noticesPath = '${root.path}/NOTICES.md';
  late final String reportPath = '${root.path}/report.json';

  static Uint8List _pe(List<String> imports, [List<int>? version]) =>
      PeBuilder(imports: imports, version: version).build();

  void write(String rel, List<int> bytes) {
    final f = File('${bundle.path}/$rel')..createSync(recursive: true);
    f.writeAsBytesSync(bytes);
  }

  Uint8List read(String rel) => File('${bundle.path}/$rel').readAsBytesSync();

  void writeManifest() {
    const vision = [
      'blackgrid_vision.dll',
      'tesseract50.dll',
      'leptonica-1.82.0.dll',
      'data/vision/tessdata/eng.traineddata',
      _markerGray,
      _markerJson,
      _firGray,
      _firJson,
    ];
    final manifest = {
      'format': 1,
      'abi': 1,
      'engineVersion': '5.0.0',
      'files': [
        for (final p in vision)
          {'path': p, 'sha256': _sha(read(p)), 'size': read(p).length},
      ],
    };
    write(
      'data/vision/runtime.manifest.json',
      utf8.encode(jsonEncode(manifest)),
    );
  }

  String get tesseractSha => _sha(read('tesseract50.dll'));

  void writeLockAndNotices({String? noticesTesseractSha, String? markerSha}) {
    final lock = {
      'format': 1,
      'inputs': [
        {
          'id': 'opencv-source',
          'name': 'opencv-4.13.0.zip',
          'version': '4.13.0',
          'urls': [_opencvUrl],
          'authoritativeUrl': _opencvUrl,
          'sha256': 'a' * 64,
          'size': 10,
          'noticeAnchor': 'opencv-4-13-0',
        },
        {
          'id': 'tesseract-nupkg',
          'name': 'tesseract.5.2.0.nupkg',
          'version': '5.2.0',
          'engineVersion': '5.0.0',
          'urls': [_nupkgUrl],
          'authoritativeUrl': _nupkgUrl,
          'sha256': 'b' * 64,
          'size': 10,
          'noticeAnchor': 'tesseract-5-0-0',
        },
        {
          'id': 'tesseract-dll',
          'name': 'tesseract50.dll',
          'version': '5.0.0',
          'engineVersion': '5.0.0',
          'extractFrom': 'tesseract-nupkg',
          'path': 'x64/tesseract50.dll',
          'bundlePath': 'tesseract50.dll',
          'sha256': tesseractSha,
          'size': read('tesseract50.dll').length,
          'noticeAnchor': 'tesseract-5-0-0',
        },
        {
          'id': 'leptonica-dll',
          'name': 'leptonica-1.82.0.dll',
          'version': '1.82.0',
          'extractFrom': 'tesseract-nupkg',
          'path': 'x64/leptonica-1.82.0.dll',
          'bundlePath': 'leptonica-1.82.0.dll',
          'sha256': _sha(read('leptonica-1.82.0.dll')),
          'size': read('leptonica-1.82.0.dll').length,
          'noticeAnchor': 'leptonica-1-82-0',
        },
        {
          'id': 'eng-traineddata',
          'name': 'eng.traineddata',
          'version': '4.1.0',
          'urls': [_modelUrl],
          'authoritativeUrl': _modelUrl,
          'bundlePath': 'data/vision/tessdata/eng.traineddata',
          'sha256': _sha(read('data/vision/tessdata/eng.traineddata')),
          'size': read('data/vision/tessdata/eng.traineddata').length,
          'noticeAnchor': 'tessdata-fast-4-1-0',
        },
      ],
    };
    File(lockPath).writeAsStringSync(jsonEncode(lock));
    final tessSha = noticesTesseractSha ?? tesseractSha;
    final grayEntrySha = markerSha ?? _sha(read(_markerGray));
    File(noticesPath).writeAsStringSync('''
# Notices

## M2 item vision runtime

<a id="opencv-4-13-0"></a>
### OpenCV 4.13.0

- **Source:** <$_opencvUrl>
- **SHA-256:** `${'a' * 64}`

<a id="tesseract-5-0-0"></a>
### Tesseract 5.0.0

- **Version:** 5.0.0 as built in package version 5.2.0
- **Source:** <$_nupkgUrl>
- **SHA-256:** package `${'b' * 64}`; dll `$tessSha`

<a id="leptonica-1-82-0"></a>
### Leptonica 1.82.0

- **Source:** <$_nupkgUrl>
- **SHA-256:** `${_sha(read('leptonica-1.82.0.dll'))}`

<a id="tessdata-fast-4-1-0"></a>
### tessdata_fast 4.1.0

- **Source:** <$_modelUrl>
- **SHA-256:** `${_sha(read('data/vision/tessdata/eng.traineddata'))}`

<a id="inspection-marker-template"></a>
### Inspection marker template

- **Files:** `$_markerGray` (SHA-256 `$grayEntrySha`), `$_markerJson` (SHA-256 `${_sha(read(_markerJson))}`)
- **Source screenshot SHA-256:** `$_screenshotSha`
- **Recipe:** inspection-marker-v1
- **Status:** game UI artwork captured by the user, not covered by Targrid's licence.

<a id="inspection-fir-template"></a>
### Inspection FIR check template

- **Files:** `$_firGray` (SHA-256 `${_sha(read(_firGray))}`), `$_firJson` (SHA-256 `${_sha(read(_firJson))}`)
- **Source screenshot SHA-256:** `$_screenshotSha`
- **Recipe:** inspection-fir-v1
- **Status:** game UI artwork captured by the user, not covered by Targrid's licence.

<a id="microsoft-visual-cpp-runtime"></a>
### Microsoft Visual C++ runtime (app-local)

- msvcp140.dll, vcruntime140.dll, vcruntime140_1.dll
- **Terms:** Distributable Code under the Microsoft Software License Terms.

## Other section
''');
  }

  List<String> get args => [
    bundle.path,
    '--report',
    reportPath,
    '--lock',
    lockPath,
    '--notices',
    noticesPath,
    '--app-icon',
    iconPath,
    '--app-logo',
    logoPath,
  ];

  Future<({int code, Map<String, Object?>? report, String err})> run([
    List<String> extra = const [],
  ]) async {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = await runCli(
      [...args, ...extra],
      out: out,
      err: err,
      mapPacks: mapPacks,
    );
    final f = File(reportPath);
    return (
      code: code,
      report: f.existsSync()
          ? jsonDecode(f.readAsStringSync()) as Map<String, Object?>
          : null,
      err: err.toString(),
    );
  }

  void dispose() => root.deleteSync(recursive: true);
}

Map<String, Object?> _step(Map<String, Object?> report, String name) =>
    ((report['steps']! as List).cast<Map<String, Object?>>()).firstWhere(
      (s) => s['name'] == name,
    );

String _failures(Map<String, Object?> report, String name) =>
    (_step(report, name)['failures']! as List).join('\n');

void main() {
  late _Fixture fx;
  setUp(() => fx = _Fixture());
  tearDown(() => fx.dispose());

  test('inventory passes on synthetic complete bundle', () async {
    final r = await fx.run();
    expect(r.code, 0, reason: '${r.err}\n${r.report}');
    final report = r.report!;
    expect(report['result'], 'pass');
    expect((report['steps']! as List).map((s) => (s as Map)['name']), [
      'inventory',
      'bindings',
      'pins',
      'imports',
      'runtimeVersions',
      'notices',
      _markerStep,
      _iconStep,
      _mapStep,
    ]);
    expect(_step(report, 'inventory')['ok'], isTrue);
    final files = (report['files']! as List).cast<Map<String, Object?>>();
    final tess = files.firstWhere((f) => f['path'] == 'tesseract50.dll');
    expect(tess['sha256'], fx.tesseractSha);
    final vc = files.firstWhere((f) => f['path'] == 'vcruntime140.dll');
    expect(vc['version'], '14.51.36247.0');
  });

  test('bundle gate rejects every map drawing format, renamed files and stale paths', () async {
    final injected = {
      '$_bundledMaps/versions/old/evidence/Blank.png': [0],
      '$_bundledMaps/versions/old/evidence/Factory.svg': [0],
      '$_bundledMaps/versions/old/artwork/factory/Base.compiler.svg': [0],
      '$_bundledMaps/versions/old/artwork/factory/Base.vec': [0],
      '$_bundledMaps/versions/old/evidence/sources.json': [0],
      'elsewhere/misplaced.svg': [0],
      'elsewhere/extensionless': [137, 80, 78, 71, 13, 10, 26, 10],
      'elsewhere/cache.json': [0x62, 0x2d, 0x88, 0, 1],
      'elsewhere/source.dat': utf8.encode('<?xml version="1.0"?><svg/>'),
    };
    for (final entry in injected.entries) {
      fx.write(entry.key, entry.value);
    }
    final r = await fx.run();
    expect(r.code, 1);
    for (final path in injected.keys) {
      expect(_failures(r.report!, _mapStep), contains(path));
    }
  });

  test('bundle gate names missing and changed approved controls', () async {
    final active =
        jsonDecode(utf8.decode(fx.read('$_bundledMaps/active.json'))) as Map;
    final root = '$_bundledMaps/versions/${active['version']}';
    const pointer = '$_bundledMaps/active.json';
    final pins = '$root/runtime-png-pins.json';
    File('${fx.bundle.path}/$pointer').deleteSync();
    fx.write(pins, utf8.encode('altered'));
    final r = await fx.run();
    expect(r.code, 1);
    expect(
      _failures(r.report!, _mapStep),
      allOf(contains(pointer), contains(pins)),
    );
  });

  test('inventory fails naming unexpected dll', () async {
    fx.write('plugins/stray_helper.dll', [0]);
    final r = await fx.run();
    expect(r.code, isNot(0));
    expect(_step(r.report!, 'inventory')['ok'], isFalse);
    expect(r.report!['result'], 'fail');
    expect(
      _failures(r.report!, 'inventory'),
      contains('plugins/stray_helper.dll'),
    );
    expect(_failures(r.report!, 'inventory'), contains('unexpected'));
  });

  test('inventory fails naming the stale Blackgrid executable', () async {
    fx.write('blackgrid.exe', [0]);
    final result = await fx.run();
    expect(result.code, isNot(0));
    expect(
      _failures(result.report!, 'inventory'),
      contains('blackgrid.exe is unexpected'),
    );
  });

  test('inventory fails naming missing model', () async {
    File('${fx.bundle.path}/data/vision/tessdata/eng.traineddata').deleteSync();
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'inventory');
    expect(text, contains('data/vision/tessdata/eng.traineddata'));
    expect(text, contains('missing'));
  });

  test('inventory fails naming missing capture library or binding', () async {
    File('${fx.bundle.path}/blackgrid_capture.dll').deleteSync();
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'inventory');
    expect(text, contains('blackgrid_capture.dll'));
    expect(text, contains('missing'));

    final fx2 = _Fixture();
    addTearDown(fx2.dispose);
    File('${fx2.bundle.path}/blackgrid_capture.dll.sha256').deleteSync();
    final r2 = await fx2.run();
    expect(r2.code, isNot(0));
    final text2 = _failures(r2.report!, 'inventory');
    expect(text2, contains('blackgrid_capture.dll.sha256'));
    expect(text2, contains('missing'));
  });

  test('inventory fails naming missing marker template or metadata', () async {
    File('${fx.bundle.path}/$_markerGray').deleteSync();
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'inventory');
    expect(text, contains(_markerGray));
    expect(text, contains('missing'));

    final fx2 = _Fixture();
    addTearDown(fx2.dispose);
    File('${fx2.bundle.path}/$_markerJson').deleteSync();
    final r2 = await fx2.run();
    expect(r2.code, isNot(0));
    final text2 = _failures(r2.report!, 'inventory');
    expect(text2, contains(_markerJson));
    expect(text2, contains('missing'));
  });

  test('inventory fails naming missing FIR template or metadata', () async {
    for (final path in [_firGray, _firJson]) {
      final missing = _Fixture();
      addTearDown(missing.dispose);
      File('${missing.bundle.path}/$path').deleteSync();
      final result = await missing.run();
      expect(result.code, isNot(0));
      expect(
        _failures(result.report!, 'inventory'),
        allOf(contains(path), contains('missing')),
      );
    }
  });

  test('FIR artwork notice rejects stale hashes and bad provenance', () async {
    final notice = File(fx.noticesPath);
    notice.writeAsStringSync(
      notice.readAsStringSync().replaceFirst(_sha(fx.read(_firGray)), '0' * 64),
    );
    var result = await fx.run();
    expect(result.code, isNot(0));
    expect(_failures(result.report!, 'notices'), contains(_firGray));

    final metadata =
        jsonDecode(utf8.decode(fx.read(_firJson))) as Map<String, dynamic>;
    metadata['crop'] = {'x': 3430, 'y': 732, 'width': 28, 'height': 28};
    fx.write(_firJson, utf8.encode(jsonEncode(metadata)));
    fx.writeManifest();
    fx.writeLockAndNotices();
    result = await fx.run();
    expect(result.code, isNot(0));
    expect(
      _failures(result.report!, 'notices'),
      allOf(contains(_firJson), contains('crop')),
    );
  });

  test('hash step fails naming capture library and both hashes', () async {
    fx.write('blackgrid_capture.dll.sha256', utf8.encode('0' * 64));
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'bindings');
    expect(text, contains('blackgrid_capture.dll'));
    expect(text, contains('0' * 64));
    expect(text, contains(_sha(fx.read('blackgrid_capture.dll'))));
  });

  test('hash step passes when manifest, sidecar and lock agree', () async {
    final r = await fx.run();
    expect(_step(r.report!, 'bindings')['ok'], isTrue);
    expect(_step(r.report!, 'pins')['ok'], isTrue);
  });

  test('hash step fails naming file and both hashes', () async {
    final expected = _sha(fx.read('blackgrid_vision.dll'));
    final changed = [...fx.read('blackgrid_vision.dll'), 0];
    fx.write('blackgrid_vision.dll', changed);
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'bindings');
    expect(text, contains('blackgrid_vision.dll'));
    expect(text, contains(expected));
    expect(text, contains(_sha(changed)));

    // The panel OCR sidecar is checked the same way.
    fx.write('blackgrid_panel_ocr.dll.sha256', utf8.encode('0' * 64));
    final r2 = await fx.run();
    final text2 = _failures(r2.report!, 'bindings');
    expect(text2, contains('blackgrid_panel_ocr.dll'));
    expect(text2, contains('0' * 64));
    expect(text2, contains(_sha(fx.read('blackgrid_panel_ocr.dll'))));
  });

  test('pin step fails when bound file diverges from lock', () async {
    final changed = [...fx.read('tesseract50.dll'), 7];
    final pinned = fx.tesseractSha;
    fx.write('tesseract50.dll', changed);
    fx.writeManifest(); // binding is valid for the new bytes
    final r = await fx.run();
    expect(r.code, isNot(0));
    expect(_step(r.report!, 'bindings')['ok'], isTrue);
    final text = _failures(r.report!, 'pins');
    expect(text, contains('tesseract50.dll'));
    expect(text, contains('pinned source'));
    expect(text, contains(pinned));
    expect(text, contains(_sha(changed)));
  });

  test('notices step passes with version url and sha per lock entry', () async {
    final r = await fx.run();
    expect(_step(r.report!, 'notices')['ok'], isTrue);
  });

  test(
    'game artwork notices step passes with file, sha and source sha',
    () async {
      final r = await fx.run();
      expect(r.code, 0, reason: '${r.err} ${r.report}');
      expect(_step(r.report!, 'notices')['ok'], isTrue);
      final files = (r.report!['files']! as List).cast<Map<String, Object?>>();
      final marker = files.firstWhere((f) => f['path'] == _markerGray);
      expect(marker['role'], 'game-artwork');
      expect(marker['sha256'], _sha(fx.read(_markerGray)));
    },
  );

  test('game artwork notices step fails naming a stale marker sha', () async {
    fx.writeLockAndNotices(markerSha: 'd' * 64);
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'notices');
    expect(text, contains(_markerGray));
    expect(text, contains(_sha(fx.read(_markerGray))));
    expect(_step(r.report!, 'inventory')['ok'], isTrue);
  });

  test(
    'game artwork notices step fails without the licence statement',
    () async {
      final notices = File(fx.noticesPath);
      notices.writeAsStringSync(
        notices.readAsStringSync().replaceAll(
          'not covered by Targrid',
          'covered by Targrid',
        ),
      );
      final r = await fx.run();
      expect(r.code, isNot(0));
      expect(_failures(r.report!, 'notices'), contains(_markerGray));
      expect(_failures(r.report!, 'notices'), contains('licence'));
    },
  );

  test(
    'game artwork notices step fails on a stale source screenshot sha',
    () async {
      final notices = File(fx.noticesPath);
      notices.writeAsStringSync(
        notices.readAsStringSync().replaceAll(_screenshotSha, 'e' * 64),
      );
      final r = await fx.run();
      expect(r.code, isNot(0));
      expect(_failures(r.report!, 'notices'), contains(_screenshotSha));
    },
  );

  test('notices step fails naming component with stale sha', () async {
    fx.writeLockAndNotices(noticesTesseractSha: 'c' * 64);
    final r = await fx.run();
    expect(r.code, isNot(0));
    final text = _failures(r.report!, 'notices');
    expect(text, contains('tesseract-dll'));
    expect(text, contains(fx.tesseractSha));
    expect(_step(r.report!, 'inventory')['ok'], isTrue);
  });

  test('absent bundle dir exits non-zero without pass report', () async {
    final out = StringBuffer();
    final err = StringBuffer();
    final missing = '${fx.root.path}/no_such_bundle';
    final code = await runCli(
      [
        missing,
        '--report',
        fx.reportPath,
        '--lock',
        fx.lockPath,
        '--notices',
        fx.noticesPath,
      ],
      out: out,
      err: err,
    );
    expect(code, isNot(0));
    expect(err.toString(), contains('no_such_bundle'));
    expect(out.toString(), isNot(contains('pass')));
    expect(File(fx.reportPath).existsSync(), isFalse);
  });

  Future<({int code, String err})> runWithReport(String report) async {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = await runCli(
      [
        fx.bundle.path,
        '--report',
        report,
        '--lock',
        fx.lockPath,
        '--notices',
        fx.noticesPath,
      ],
      out: out,
      err: err,
    );
    return (code: code, err: err.toString());
  }

  test('report path equal to the lock is refused unchanged', () async {
    final before = File(fx.lockPath).readAsStringSync();
    final r = await runWithReport(fx.lockPath);
    expect(r.code, 2);
    expect(r.err, contains('refusing report path'));
    expect(File(fx.lockPath).readAsStringSync(), before);
  });

  test('report path inside the bundle is refused', () async {
    final inside = '${fx.bundle.path}/data/report.json';
    final r = await runWithReport(inside);
    expect(r.code, 2);
    expect(r.err, contains('refusing report path'));
    expect(File(inside).existsSync(), isFalse);
  });

  test('report path under a linked directory is refused', () async {
    final target = Directory('${fx.root.path}/real')..createSync();
    // A junction on Windows, a symbolic link elsewhere.
    final link = '${fx.root.path}/linked';
    Link(link).createSync(target.path);
    final r = await runWithReport('$link/report.json');
    expect(r.code, 2);
    expect(r.err, contains('symbolic link or junction'));
    expect(File('${target.path}/report.json').existsSync(), isFalse);
  });

  test(
    'stale report temp hard-linked to the lock is not written through',
    () async {
      final before = File(fx.lockPath).readAsStringSync();
      final temp = '${fx.reportPath}.tmp';
      final made = Platform.isWindows
          ? Process.runSync('fsutil', [
              'hardlink',
              'create',
              File(temp).absolute.path.replaceAll('/', r'\'),
              File(fx.lockPath).absolute.path.replaceAll('/', r'\'),
            ])
          : Process.runSync('ln', [fx.lockPath, temp]);
      expect(made.exitCode, 0, reason: '${made.stdout}${made.stderr}');
      await fx.run();
      expect(File(fx.lockPath).readAsStringSync(), before);
      expect(File(fx.reportPath).existsSync(), isTrue);
    },
  );

  group('bundled map marker icons', () {
    String bundled(String rel) => '$_bundledMarkerDir/$rel';

    test('map-marker-icons passes on a bundle holding the manifest and every '
        'compiled icon', () async {
      final r = await fx.run();
      expect(r.code, 0, reason: '${r.err} ${r.report}');
      expect(_step(r.report!, _markerStep)['ok'], isTrue);
      expect(_failures(r.report!, _markerStep), isEmpty);
      expect(r.report!['result'], 'pass');
    });

    test('map-marker-icons names an unlisted .vec, .svg or .png as '
        'unexpected', () async {
      fx.write(bundled('compiled/skull_alt.vec'), [1]);
      fx.write(bundled('skull_alt.svg'), [2]);
      fx.write(bundled('compiled/skull_alt.png'), [3]);
      Directory('${fx.bundle.path}/${bundled('extra')}').createSync();
      final r = await fx.run();
      expect(r.code, 1);
      final text = _failures(r.report!, _markerStep);
      for (final name in [
        'compiled/skull_alt.vec',
        'skull_alt.svg',
        'compiled/skull_alt.png',
        'extra',
      ]) {
        expect(text, contains('${bundled(name)} is unexpected'));
      }
      expect(_step(r.report!, 'inventory')['ok'], isTrue);
    });

    test(
      'map-marker-icons names an altered compiled icon or manifest',
      () async {
        final icon = bundled('compiled/hazards.vec');
        fx.write(icon, [...fx.read(icon), 0]);
        final r = await fx.run();
        expect(r.code, 1);
        final text = _failures(r.report!, _markerStep);
        expect(text, contains(icon));
        expect(text, contains('differs'));
        expect(text, isNot(contains('manifest.json')));

        final fx2 = _Fixture();
        addTearDown(fx2.dispose);
        final manifest = bundled('manifest.json');
        fx2.write(manifest, [...fx2.read(manifest), 0x0a]);
        final r2 = await fx2.run();
        expect(r2.code, 1);
        final text2 = _failures(r2.report!, _markerStep);
        expect(text2, contains(manifest));
        expect(text2, contains('differs'));
      },
    );

    test("map-marker-icons reports the set check's failures for a stale hash "
        'and exits 1', () async {
      final manifest = fx.copyRepoSet('stale_set');
      final file = File(manifest);
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final icons = (json['icons']! as List).cast<Map<String, Object?>>();
      final stale = icons.first['sha256']! as String;
      icons.first['sha256'] = '0' * 64;
      file.writeAsStringSync(jsonEncode(json));
      final r = await fx.run(['--marker-icons', manifest]);
      expect(r.code, 1);
      final failures = (_step(r.report!, _markerStep)['failures']! as List)
          .cast<String>();
      expect(failures, hasLength(1));
      expect(failures.single, startsWith('provenance: quest_items.svg: stale'));
      expect(failures.single, contains('0' * 64));
      expect(failures.single, contains(stale));
    });

    test(
      'map-marker-icons names a missing directory or compiled icon',
      () async {
        final icon = bundled('compiled/locks.vec');
        File('${fx.bundle.path}/$icon').deleteSync();
        final r = await fx.run();
        expect(r.code, 1);
        expect(_failures(r.report!, _markerStep), contains('$icon is missing'));

        final fx2 = _Fixture();
        addTearDown(fx2.dispose);
        Directory('${fx2.bundle.path}/$_bundledMarkerDir')
            .deleteSync(recursive: true);
        final r2 = await fx2.run();
        expect(r2.code, 1);
        expect(
          _failures(r2.report!, _markerStep),
          contains('$_bundledMarkerDir is missing'),
        );
      },
    );

    test(
      'map-marker-icons refuses a report path equal to the marker manifest',
      () async {
        final manifest = fx.copyRepoSet('report_set');
        final before = File(manifest).readAsBytesSync();
        final out = StringBuffer();
        final err = StringBuffer();
        final code = await runCli(
          [
            ...fx.args.take(1),
            '--lock',
            fx.lockPath,
            '--notices',
            fx.noticesPath,
            '--marker-icons',
            manifest,
            '--report',
            manifest,
          ],
          out: out,
          err: err,
        );
        expect(code, 2);
        expect(err.toString(), contains('refusing report path'));
        expect(File(manifest).readAsBytesSync(), before);
      },
    );
  });

  group('executable application icon', () {
    test('app-icon step passes listing ten sizes when the exe icon group '
        'equals the ico', () async {
      final r = await fx.run();
      expect(r.code, 0, reason: '${r.err} ${r.report}');
      final step = _step(r.report!, _iconStep);
      expect(step['ok'], isTrue);
      expect(step['failures'], isEmpty);
      expect((step['details']! as List).cast<String>(), [
        for (final size in icoRequiredSizes) '${size}x$size 32-bit',
        'app_icon.vec',
      ]);
    });

    test('a bundle without the logo vec fails the app-icon step naming the '
        'path', () async {
      File('${fx.bundle.path}/$_bundledLogo').deleteSync();
      final r = await fx.run();
      expect(r.code, 1);
      final text = _failures(r.report!, _iconStep);
      expect(text, contains('$_bundledLogo is missing'));
      expect(_step(r.report!, 'inventory')['ok'], isTrue);

      // An unreadable committed logo is named as such.
      final fx2 = _Fixture();
      addTearDown(fx2.dispose);
      File(fx2.logoPath).deleteSync();
      final r2 = await fx2.run();
      expect(r2.code, 1);
      expect(
        _failures(r2.report!, _iconStep),
        contains('app_icon.vec is unreadable'),
      );
    });

    test('a bundled logo vec that differs fails the app-icon step, also when '
        'the exe icon is unreadable', () async {
      fx.write(_bundledLogo, [..._logoBytes, 0]);
      final r = await fx.run();
      expect(r.code, 1);
      expect(
        _failures(r.report!, _iconStep),
        contains('app_icon.vec differs between the bundle and the checkout'),
      );

      fx.write('targrid.exe', PeBuilder(imports: ['KERNEL32.dll']).build());
      final r2 = await fx.run();
      expect(r2.code, 1);
      final text = _failures(r2.report!, _iconStep);
      expect(text, contains('executable icon group is unreadable'));
      expect(
        text,
        contains('app_icon.vec differs between the bundle and the checkout'),
      );
    });

    test('a report path equal to the app logo is refused unchanged', () async {
      final before = File(fx.logoPath).readAsBytesSync();
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await runCli(
        [...fx.args, '--report', fx.logoPath],
        out: out,
        err: err,
      );
      expect(code, 2);
      expect(err.toString(), contains('refusing report path'));
      expect(File(fx.logoPath).readAsBytesSync(), before);
    });

    test('the Flutter default icon group fails naming duplicate 16, 32, 48 '
        'and missing 20, 24, 40, 64, 96, 128', () async {
      fx.writeExe(_imagesOf(File(_flutterDefaultIco).readAsBytesSync()));
      final r = await fx.run();
      expect(r.code, 1);
      expect(r.report!['result'], 'fail');
      expect(_step(r.report!, _iconStep)['ok'], isFalse);
      final text = _failures(r.report!, _iconStep);
      expect(text, contains('duplicate sizes in the executable: 16, 32, 48'));
      for (final size in [20, 24, 40, 64, 96, 128]) {
        expect(
          text,
          contains('${size}x$size 32-bit is missing from the executable'),
        );
      }
      expect(text, contains('16x16 4-bit is missing from app_icon.ico'));
      expect(text, contains('16x16 32-bit differs'));
      expect(_step(r.report!, 'imports')['ok'], isTrue);
    });

    test('app-icon names a key present twice on one side', () async {
      final images = _imagesOf(File(fx.iconPath).readAsBytesSync());
      fx.writeExe([...images, images.first]);
      final r = await fx.run();
      expect(r.code, 1);
      final text = _failures(r.report!, _iconStep);
      expect(text, contains('duplicate sizes in the executable: 16'));
      expect(text, contains('16x16 32-bit appears more than once'));
    });

    test('app-icon names a key whose bytes differ', () async {
      final images = _imagesOf(File(fx.iconPath).readAsBytesSync());
      final altered = [
        for (final image in images)
          if (image.width == 48)
            IcoImage(
              width: 48,
              height: 48,
              planes: 1,
              bitCount: 32,
              bytes: Uint8List.fromList(image.bytes)..[0] ^= 0xFF,
            )
          else
            image,
      ];
      fx.writeExe(altered);
      final r = await fx.run();
      expect(r.code, 1);
      final text = _failures(r.report!, _iconStep);
      expect(text, contains('48x48 32-bit differs'));
      expect(text, isNot(contains('missing')));
    });

    test(
      'app-icon fails with the reason for an unreadable icon group',
      () async {
        fx.write('targrid.exe', PeBuilder(imports: ['KERNEL32.dll']).build());
        final r = await fx.run();
        expect(r.code, 1);
        expect(
          _failures(r.report!, _iconStep),
          contains('executable icon group is unreadable: no resource'),
        );
      },
    );

    test(
      'app-icon fails with the reason for an unreadable or missing ico',
      () async {
        File(fx.iconPath).writeAsBytesSync([1, 2, 3]);
        final r = await fx.run();
        expect(r.code, 1);
        expect(
          _failures(r.report!, _iconStep),
          contains('app_icon.ico is unreadable'),
        );
        File(fx.iconPath).deleteSync();
        final r2 = await fx.run();
        expect(r2.code, 1);
        expect(
          _failures(r2.report!, _iconStep),
          contains('app_icon.ico is unreadable: file not found'),
        );
      },
    );

    test('app-icon fails when targrid.exe is missing', () async {
      File('${fx.bundle.path}/targrid.exe').deleteSync();
      final r = await fx.run();
      expect(r.code, 1);
      expect(
        _failures(r.report!, _iconStep),
        contains('targrid.exe is missing'),
      );
    });
  });

  group('marker provenance', () {
    Uint8List meta(Map<String, Object?> overrides) => utf8.encode(
      jsonEncode({
        'sourceSha256': 'ab' * 32,
        'sourceWidth': 2560,
        'sourceHeight': 1440,
        'footprint': 21,
        'origin': {'x': 4, 'y': 6},
        ...overrides,
      }),
    );

    test('complete, consistent provenance passes', () {
      expect(markerProvenanceFailures(meta({})), isEmpty);
      expect(
        markerProvenanceFailures(
          meta({'sourceWidth': 1920, 'sourceHeight': 1080, 'footprint': 16}),
        ),
        isEmpty,
      );
    });

    test('a source too large for exact arithmetic is named as such', () {
      expect(
        markerProvenanceFailures(meta({'sourceWidth': 9223372036854775807}))
            .single,
        contains('exceeds the maximum'),
      );
    });

    test('each malformed or inconsistent field fails', () {
      final bad = <String, Map<String, Object?>>{
        'short sha': {'sourceSha256': 'abc'},
        'sha of another type': {'sourceSha256': 7},
        'missing size': {'sourceWidth': null},
        'zero height': {'sourceHeight': 0},
        'below 1080p scale with a zero footprint': {
          'sourceWidth': 1,
          'sourceHeight': 1,
          'footprint': 0,
          'origin': {'x': 0, 'y': 0},
        },
        'one pixel short of 1080p': {
          'sourceWidth': 1920,
          'sourceHeight': 1079,
          'footprint': 15,
        },
        'footprint off the size': {'footprint': 16},
        'missing footprint': {'footprint': null},
        'missing origin': {'origin': null},
        'origin past the edge': {
          'origin': {'x': 2550, 'y': 6},
        },
        'negative origin': {
          'origin': {'x': -1, 'y': 6},
        },
        'origin at the integer limit': {
          'origin': {'x': 9223372036854775807, 'y': 6},
        },
      };
      for (final MapEntry(:key, :value) in bad.entries) {
        expect(markerProvenanceFailures(meta(value)), isNotEmpty, reason: key);
      }
    });

    test('the notices step reports the marker provenance', () async {
      final m = jsonDecode(utf8.decode(fx.read(_markerJson))) as Map;
      m.remove('origin');
      fx.write(_markerJson, utf8.encode(jsonEncode(m)));
      fx.writeLockAndNotices();
      final r = await fx.run();
      expect(r.code, isNot(0));
      expect(_failures(r.report!, 'notices'), contains('origin'));
    });
  });

  group('game artwork provenance', () {
    const shaA =
        '1111111111111111111111111111111111111111111111111111111111111111';
    const shaB =
        '2222222222222222222222222222222222222222222222222222222222222222';
    final files = <String, List<int>>{
      'data/a/one.gray': [1],
      'data/a/one.json': utf8.encode(
        jsonEncode({'sourceSha256': shaA, 'recipe': 'recipe-a'}),
      ),
      'data/b/two.gray': [2],
      'data/b/two.json': utf8.encode(
        jsonEncode({'sourceSha256': shaB, 'recipe': 'recipe-b'}),
      ),
    };
    Uint8List? bytesOf(String rel) {
      final b = files[rel];
      return b == null ? null : Uint8List.fromList(b);
    }

    String entry(String anchor, String stem, String sha, String recipe) =>
        '''
<a id="$anchor"></a>
### $anchor

- **Files:** `$stem.gray` (SHA-256 `${_sha(files['$stem.gray']!)}`), `$stem.json` (SHA-256 `${_sha(files['$stem.json']!)}`)
- **Source screenshot SHA-256:** `$sha`
- **Recipe:** $recipe
- **Status:** $gameArtworkStatement.
''';

    final artwork = <GameArtworkEntry>[
      (path: 'data/a/one.gray', noticeAnchor: 'art-a'),
      (path: 'data/a/one.json', noticeAnchor: 'art-a'),
      (path: 'data/b/two.gray', noticeAnchor: 'art-b'),
      (path: 'data/b/two.json', noticeAnchor: 'art-b'),
    ];

    test('each artwork is checked against its own metadata', () {
      final notices =
          '# N\n\n'
          '${entry('art-a', 'data/a/one', shaA, 'recipe-a')}\n'
          '${entry('art-b', 'data/b/two', shaB, 'recipe-b')}';
      expect(gameArtworkNoticeFailures(artwork, notices, bytesOf), isEmpty);
    });

    test('an artwork entry carrying another artwork provenance fails', () {
      final notices =
          '# N\n\n'
          '${entry('art-a', 'data/a/one', shaB, 'recipe-b')}\n'
          '${entry('art-b', 'data/b/two', shaB, 'recipe-b')}';
      final failures = gameArtworkNoticeFailures(artwork, notices, bytesOf);
      expect(failures, isNotEmpty);
      expect(failures.every((f) => f.startsWith('data/a/one.')), isTrue);
      expect(failures.join('\n'), allOf(contains(shaA), contains('recipe-a')));
    });

    test('an artwork file whose bytes are unavailable fails', () {
      final notices =
          '# N\n\n'
          '${entry('art-a', 'data/a/one', shaA, 'recipe-a')}\n'
          '${entry('art-b', 'data/b/two', shaB, 'recipe-b')}';
      final failures = gameArtworkNoticeFailures(
        artwork,
        notices,
        (rel) => rel == 'data/b/two.gray' ? null : bytesOf(rel),
      );
      expect(failures, [
        'data/b/two.gray: file bytes unavailable, sha256 not verified',
      ]);
    });

    test('non-string provenance fields are failures, not crashes', () {
      final malformed = {
        ...files,
        'data/a/one.json': utf8.encode(
          jsonEncode({
            'sourceSha256': 42,
            'recipe': ['recipe-a'],
          }),
        ),
      };
      final notices =
          '# N\n\n'
          '${entry('art-a', 'data/a/one', shaA, 'recipe-a')}\n'
          '${entry('art-b', 'data/b/two', shaB, 'recipe-b')}';
      final failures = gameArtworkNoticeFailures(artwork, notices, (rel) {
        final b = malformed[rel];
        return b == null ? null : Uint8List.fromList(b);
      });
      expect(
        failures,
        containsAll([
          'data/a/one.json: metadata sourceSha256 is not a string',
          'data/a/one.json: metadata recipe is not a string',
        ]),
      );
      expect(failures.every((f) => f.startsWith('data/a/one.')), isTrue);
    });

    test('file path and recipe match without case', () {
      final upper = entry('art-a', 'data/a/one', shaA, 'recipe-a')
          .replaceAll('data/a/one', 'DATA/A/ONE')
          .replaceAll('recipe-a', 'RECIPE-A');
      final notices =
          '# N\n\n'
          '$upper\n'
          '${entry('art-b', 'data/b/two', shaB, 'recipe-b')}';
      expect(gameArtworkNoticeFailures(artwork, notices, bytesOf), isEmpty);
    });
  });
}
