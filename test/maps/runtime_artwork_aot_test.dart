@Tags(['qualification'])
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('release install reproduces the pinned worktree cache and independent re-encodings', () async {
    final directory = await Directory.systemTemp.createTemp('targrid-map-aot-');
    addTearDown(() => directory.delete(recursive: true));
    final executable =
        '${directory.path}/artwork-aot${Platform.isWindows ? '.exe' : ''}';
    final compile = await Process.run('dart', [
      'compile',
      'exe',
      'test/maps/support/runtime_artwork_aot.dart',
      '-o',
      executable,
    ], runInShell: Platform.isWindows);
    expect(compile.exitCode, 0, reason: '${compile.stdout}\n${compile.stderr}');
    final result = await Process.run(executable, [directory.path]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    stdout.write(result.stdout);
    expect(
      result.stdout,
      contains('Cached AOT: 13 maps, 1296 output paths, 0 fake HTTP requests'),
    );
    expect(
      result.stdout,
      contains(
        'Re-encoded AOT: 13 maps, 1296 output paths, 2 fake HTTP requests',
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
