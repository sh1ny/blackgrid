import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final lock = await File(args.single).open(mode: FileMode.append);
  try {
    await lock.lock(FileLock.shared);
    stdout.writeln('locked');
    await stdout.flush();
    await stdin.transform(utf8.decoder).transform(const LineSplitter()).first;
  } finally {
    await lock.close();
  }
}
