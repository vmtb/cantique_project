import 'dart:io';

import 'package:cantique/offline/cantique_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late CantiqueStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cantique_store_');
    store = CantiqueStore(dir: dir, loadBundled: () async => '[{"id":1}]');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('loads bundled when no local file', () async {
    expect(await store.load(), [
      {'id': 1}
    ]);
  });

  test('prefers local file after saveIfValid', () async {
    expect(
        await store.saveIfValid([
          {'id': 2}
        ]),
        true);
    expect(await store.load(), [
      {'id': 2}
    ]);
  });

  test('falls back to bundled when local file is corrupt', () async {
    File('${dir.path}/cantiques.json').writeAsStringSync('[{"id":');
    expect(await store.load(), [
      {'id': 1}
    ]);
  });

  test('rejects empty list / non-list', () async {
    expect(await store.saveIfValid([]), false);
    expect(await store.saveIfValid({'error': 'x'}), false);
    expect(await store.saveIfValid('<html>'), false);
    expect(File('${dir.path}/cantiques.json').existsSync(), false);
  });

  test('no tmp file left after save', () async {
    await store.saveIfValid([
      {'id': 3}
    ]);
    expect(File('${dir.path}/cantiques.json.tmp').existsSync(), false);
  });

  group('with a strict validator', () {
    late CantiqueStore strict;
    setUp(() {
      strict = CantiqueStore(
        dir: dir,
        loadBundled: () async => '[{"id":1,"title":"t"}]',
        validate: (b) => b is List && b.isNotEmpty && b.every((e) => e is Map && e['title'] is String),
      );
    });

    test('rejects a non-empty list of malformed entries', () async {
      expect(
          await strict.saveIfValid([
            {'id': 1}
          ]),
          false);
      expect(File('${dir.path}/cantiques.json').existsSync(), false);
    });

    test('local file failing the validator falls back to bundled', () async {
      File('${dir.path}/cantiques.json').writeAsStringSync('[{"id":2}]');
      expect(await strict.load(), [
        {'id': 1, 'title': 't'}
      ]);
    });
  });
}
