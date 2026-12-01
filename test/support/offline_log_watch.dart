import 'dart:async';
import 'dart:io';

/// Drives offline scans explicitly; optionally simulates a locked log.
Future<T> withoutLogWatcher<T>(
  Directory root,
  Future<T> Function() body, {
  bool Function(File file)? fails,
}) async {
  final parent = Zone.current;
  final directories = {
    root.path.replaceAll('\\', '/'): root,
    await for (final entry in root.list())
      if (entry is Directory) entry.path.replaceAll('\\', '/'): entry,
  };
  return IOOverrides.runZoned(
    body,
    createDirectory: (path) {
      final directory = directories[path.replaceAll('\\', '/')];
      return directory == null
          ? parent.run(() => Directory(path))
          : _LogDirectory(directory, fails ?? (_) => false);
    },
  );
}

class _LogDirectory implements Directory {
  _LogDirectory(this.directory, this.fails);

  final Directory directory;
  final bool Function(File file) fails;

  @override
  String get path => directory.path;

  @override
  Future<bool> exists() => directory.exists();

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) async* {
    await for (final entry in directory.list(
      recursive: recursive,
      followLinks: followLinks,
    )) {
      if (entry is Directory) {
        yield _LogDirectory(entry, fails);
      } else if (entry is File && fails(entry)) {
        yield _LockedLog(entry);
      } else {
        yield entry;
      }
    }
  }

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Unexpected directory operation: ${invocation.memberName}',
  );
}

class _LockedLog implements File {
  _LockedLog(this.file);

  final File file;

  @override
  String get path => file.path;

  @override
  Future<FileStat> stat() => file.stat();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      throw FileSystemException('locked for the test', path);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Unexpected file operation: ${invocation.memberName}',
  );
}
