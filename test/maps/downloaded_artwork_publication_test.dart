@Tags(['qualification'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:targrid/maps/live_map_normalizer.dart' show canonicalJson;
import 'package:test/test.dart';

import '../../tool/maps/pack.dart';
import '../../tool/maps/pinned_artwork.dart';

void main() {
  test(
    'rederives a downloaded stage and publishes only the checked copy',
    () async {
      final root = await Directory.systemTemp.createTemp('checked-stage-');
      addTearDown(() => root.delete(recursive: true));
      final current = await verifyCommittedGeneration(Directory('assets/maps'));
      final packs = Directory('${root.path}/packs');
      await promoteCandidate(current.directory, packs);
      final pubspec = File('${root.path}/pubspec.yaml');
      const prior =
          'flutter:\n  assets:\n$mapPackAssetsBegin\n$mapPackAssetsEnd\n';
      await pubspec.writeAsString(prior);
      final baseline = await MapBuildContext.fromGeneration(current);
      final toolchain = {
        ...(current.manifest['toolchain'] as Map).cast<String, String>(),
        'dart': 'reviewed-test-provenance',
      };
      final offline = PinnedArtworkInputs(cacheOnly: true);
      final staged = await stageArtworkRefresh(
        packs,
        pubspec,
        stage: Directory('${root.path}/stage'),
        toolchain: toolchain,
        reviewedContext: baseline,
        artworkInputs: offline,
        fetch: (_) async =>
            fail('the stage unexpectedly fetched non-art evidence'),
      );
      final original = packFile(staged.candidate, 'manifest.json');
      final bytes = await original.readAsBytes();
      final notice = packFile(staged.candidate, 'NOTICE.txt');
      final originalNotice = await notice.readAsBytes();
      final replacement = utf8.encode('Staged but not reviewed');
      final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final entries = (manifest['outputs'] as List).cast<Map>();
      entries.singleWhere((entry) => entry['path'] == 'NOTICE.txt')['sha256'] =
          sha256.convert(replacement).toString();
      await notice.writeAsBytes(replacement);
      await original.writeAsString(canonicalJson(manifest));
      Future<MapPackRefresh> publish({
        MapPackPublicationOperations? operations,
      }) => publishStagedCandidate(
        staged.candidate,
        packs,
        pubspec,
        assetRoot: 'assets/maps',
        reviewedContext: baseline,
        toolchain: toolchain,
        artworkInputs: offline,
        operations: operations,
      );
      await expectLater(
        publish(),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            allOf(contains('independently reproduced'), contains('NOTICE.txt')),
          ),
        ),
      );
      expect((await verifyCommittedGeneration(packs)).id, current.id);
      expect(await pubspec.readAsString(), prior);

      await notice.writeAsBytes(originalNotice);
      await original.writeAsBytes(bytes);
      final operations = _PausePublication(notice, replacement);
      final promoted = publish(operations: operations);
      await Future.any([
        operations.reached.future,
        promoted.then<void>((_) => fail('publication did not pause')),
      ]);
      try {
        expect((await verifyCommittedGeneration(packs)).id, current.id);
        expect(await pubspec.readAsString(), prior);
      } finally {
        operations.resume.complete();
      }
      final result = await promoted;
      expect(result.id, sha256.convert(bytes).toString());
      expect(result.id, isNot(current.id));
      expect(await notice.readAsBytes(), replacement);
      final installed = await verifyCommittedGeneration(packs);
      expect(
        await packFile(installed.directory, 'NOTICE.txt').readAsBytes(),
        originalNotice,
      );
      expect(
        await pubspec.readAsString(),
        contains('versions/${result.id}/manifest.json'),
      );
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

class _PausePublication implements MapPackPublicationOperations {
  _PausePublication(this.originalStageNotice, this.replacement);
  final File originalStageNotice;
  final List<int> replacement;
  final reached = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<void> stagePubspec(File temporary, String contents) async {
    await temporary.writeAsString(contents, flush: true);
    await originalStageNotice.writeAsBytes(Uint8List.fromList(replacement));
    reached.complete();
    await resume.future;
  }

  @override
  Future<String> promote(Directory candidate, Directory packs) =>
      promoteCandidate(candidate, packs);
  @override
  Future<void> renamePubspec(File temporary, File destination) async =>
      temporary.rename(destination.path);
  @override
  Future<List<String>> prune(Directory packs, String activeId) =>
      pruneSupersededGenerations(packs, activeId);
  @override
  Future<void> cleanup(Directory candidate) async =>
      candidate.delete(recursive: true);
}
