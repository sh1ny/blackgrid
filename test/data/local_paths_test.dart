import 'dart:io';

import 'package:targrid/data/database.dart';
import 'package:targrid/data/local_paths.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory data;
  final sep = Platform.pathSeparator;
  const channel = MethodChannel(localDataChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    data = Directory.systemTemp.createTempSync('targrid-paths-');
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'localDataPath' ? data.path : null,
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      data.deleteSync(recursive: true);
    });
  });

  File databaseAt(String directory, String name) =>
      File('${data.path}$sep$directory$sep$name.sqlite');

  Future<void> seed(File file, GameMode mode) async {
    await file.parent.create(recursive: true);
    final db = BlackgridDatabase.open(file);
    try {
      await db.saveSettings(AppSettings(mode: mode));
    } finally {
      await db.close();
    }
  }

  Future<GameMode> readMode(LocalPaths paths) async {
    final db = BlackgridDatabase.open(paths.database);
    try {
      return (await db.readSettings()).settings.mode;
    } finally {
      await db.close();
    }
  }

  test('a fresh profile opens a Targrid database with defaults', () async {
    final paths = await LocalPaths.resolve();
    expect(paths.database.path, databaseAt('Targrid', 'targrid').path);
    final db = BlackgridDatabase.open(paths.database);
    try {
      expect((await db.readSettings()).settings.mode, GameMode.unknown);
      expect((await db.readPins()).pins, isEmpty);
      expect((await db.readActivity()).rows, isEmpty);
    } finally {
      await db.close();
    }
    expect(paths.database.existsSync(), isTrue);
    expect(databaseAt('Blackgrid', 'blackgrid').parent.existsSync(), isFalse);
  });

  test(
    'a legacy-only profile stays untouched and its settings are not loaded',
    () async {
      final old = databaseAt('Blackgrid', 'blackgrid');
      await seed(old, GameMode.pvp);
      final before = await old.readAsBytes();
      final paths = await LocalPaths.resolve();
      expect(await readMode(paths), GameMode.unknown);
      expect(await old.readAsBytes(), before);
      expect(databaseAt('Targrid', 'targrid').existsSync(), isTrue);
    },
  );

  test('both profiles exist and only Targrid data is reopened', () async {
    final old = databaseAt('Blackgrid', 'blackgrid');
    await seed(old, GameMode.pvp);
    await seed(databaseAt('Targrid', 'targrid'), GameMode.pve);
    final before = await old.readAsBytes();
    expect(await readMode(await LocalPaths.resolve()), GameMode.pve);
    expect(await old.readAsBytes(), before);
  });

  test('a blocked Targrid root does not fall back', () async {
    final old = databaseAt('Blackgrid', 'blackgrid');
    await seed(old, GameMode.pvp);
    final before = await old.readAsBytes();
    await File('${data.path}${sep}Targrid').writeAsString('not a directory');
    await expectLater(
      LocalPaths.resolve(),
      throwsA(isA<FileSystemException>()),
    );
    expect(await old.readAsBytes(), before);
  });

  test('recordings resolve under Targrid', () async {
    final paths = await LocalPaths.resolve();
    expect(paths.scanFrames.path, '${data.path}${sep}Targrid${sep}scan-frames');
  });

  test('logs directory lives under the data root', () {
    final root = Directory('data-root');
    expect(
      LocalPaths(Directory('data-root')).logs.path,
      '${root.path}${Platform.pathSeparator}logs',
    );
  });

  test('item icons directory lives under the data root', () {
    final root = Directory('data-root');
    expect(
      LocalPaths(root).itemIcons.path,
      '${root.path}${Platform.pathSeparator}item-icons',
    );
  });

  test('resolve does not need the logs directory', () async {
    final root = Directory('${data.path}${sep}Targrid')..createSync();
    // A file where the logs directory would go must not block startup; the
    // timing log reports it as unavailable on its first write instead.
    File('${root.path}${Platform.pathSeparator}logs').writeAsStringSync('x');

    final paths = await LocalPaths.resolve();

    expect(paths.root.path, root.path);
    expect(
      Directory('${root.path}${Platform.pathSeparator}credentials')
          .existsSync(),
      isFalse,
      reason: 'resolve no longer creates the retired credentials folder',
    );
  });
}
