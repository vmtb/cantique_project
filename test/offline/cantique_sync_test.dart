import 'dart:async';
import 'dart:io';

import 'package:cantique/offline/cantique_store.dart';
import 'package:cantique/offline/cantique_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late CantiqueStore store;
  late List<List<dynamic>> received;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cantique_sync_');
    store = CantiqueStore(dir: dir, loadBundled: () async => '[{"id":1}]');
    received = [];
  });

  tearDown(() => dir.deleteSync(recursive: true));

  CantiqueSync make(Future<dynamic> Function() fetchRaw) =>
      CantiqueSync(store: store, fetchRaw: fetchRaw, onRaw: received.add);

  test('loadLocal returns bundled first', () async {
    expect(await make(() async => null).loadLocal(), [
      {'id': 1}
    ]);
  });

  test('successful sync saves and calls onRaw', () async {
    final sync = make(() async => [
          {'id': 2}
        ]);
    expect(await sync.sync(), true);
    expect(received, [
      [
        {'id': 2}
      ]
    ]);
    expect(await sync.loadLocal(), [
      {'id': 2}
    ]);
  });

  test('keeps list when server returns invalid body', () async {
    for (final body in <dynamic>[[], {'message': 'error'}, null]) {
      final sync = make(() async => body);
      expect(await sync.sync(), false, reason: '$body');
      expect(await sync.loadLocal(), [
        {'id': 1}
      ]);
    }
    expect(received, isEmpty);
  });

  test('network exception returns false', () async {
    final sync = make(() async => throw Exception('offline'));
    expect(await sync.sync(), false);
    expect(received, isEmpty);
  });

  test('concurrent sync calls share one request', () async {
    var calls = 0;
    var gate = Completer<void>();
    final sync = make(() async {
      calls++;
      await gate.future;
      return [
        {'id': 2}
      ];
    });
    final a = sync.sync();
    final b = sync.sync();
    gate.complete();
    expect(await a, await b);
    expect(calls, 1);
    gate = Completer<void>()..complete();
    await sync.sync();
    expect(calls, 2);
  });

  test('storage error returns false instead of throwing', () async {
    final broken = CantiqueStore(dir: Directory('${dir.path}/missing/dir'), loadBundled: () async => '[{"id":1}]');
    final sync = CantiqueSync(store: broken, fetchRaw: () async => [{'id': 2}], onRaw: received.add);
    expect(await sync.sync(), false);
    expect(received, isEmpty);
  });

  test('onRaw error returns false instead of throwing', () async {
    final sync = CantiqueSync(store: store, fetchRaw: () async => [{'id': 2}], onRaw: (_) => throw const FileSystemException('disk'));
    expect(await sync.sync(), false);
  });
}
