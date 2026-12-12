import 'dart:async';
import 'dart:io';

import 'package:cantique/offline/audio_downloader.dart';
import 'package:flutter_test/flutter_test.dart';

const host = 'https://h/';

Future<void> pumpUntil(bool Function() cond) async {
  final end = DateTime.now().add(const Duration(seconds: 2));
  while (!cond()) {
    if (DateTime.now().isAfter(end)) fail('timeout waiting for condition');
    await Future.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  late Directory dir;
  late List<DownloadStatus> states;
  late List<String> fetched;
  late Set<String> failOnce;
  late AudioDownloader dl;
  Completer<void>? gate;

  final raw = [
    {'id': 1, 'song_url': 'storage/a.mp3'},
    {'id': 2, 'song_url': ''},
    {'id': 3, 'song_url': 'storage/b.mp3'},
  ];

  File audio(String name) => File('${dir.path}/audios/$name');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('audio_dl_');
    states = [];
    fetched = [];
    failOnce = {};
    gate = null;
    dl = AudioDownloader(
      dir: dir,
      host: host,
      retryDelay: const Duration(milliseconds: 10),
      onStatus: states.add,
      fetch: (url, savePath) async {
        fetched.add(url);
        if (gate != null && fetched.length == 1) await gate!.future;
        if (failOnce.remove(url)) {
          File(savePath).writeAsStringSync('partial');
          throw Exception('offline');
        }
        File(savePath).writeAsStringSync('x');
      },
    );
  });

  tearDown(() {
    dl.dispose();
    dir.deleteSync(recursive: true);
  });

  test('audioFileName', () {
    expect(audioFileName('storage/cantiques/x.mp3'), 'x.mp3');
    expect(audioFileName(''), '');
  });

  test('ignores cantiques without audio', () async {
    dl.start(raw);
    await pumpUntil(() => states.isNotEmpty && states.last.phase == DownloadPhase.finished);
    expect(states.last.total, 2);
    expect(states.last.done, 2);
    expect(fetched, ['${host}storage/a.mp3', '${host}storage/b.mp3']);
  });

  test('downloads missing files then finished', () async {
    dl.start(raw);
    await pumpUntil(() => states.isNotEmpty && states.last.phase == DownloadPhase.finished);
    expect(audio('a.mp3').existsSync(), true);
    expect(audio('b.mp3').existsSync(), true);
    expect(dl.isLocal('a.mp3'), true);
  });

  test('nothing to do is idle', () async {
    Directory('${dir.path}/audios').createSync(recursive: true);
    audio('a.mp3').writeAsStringSync('x');
    audio('b.mp3').writeAsStringSync('x');
    dl.start(raw);
    await Future.delayed(const Duration(milliseconds: 30));
    expect(states, [const DownloadStatus(2, 2, DownloadPhase.idle)]);
    expect(fetched, isEmpty);
  });

  test('network failure pauses and retry resumes', () async {
    failOnce = {'${host}storage/a.mp3'};
    dl.start(raw);
    await pumpUntil(() => states.isNotEmpty && states.last.phase == DownloadPhase.finished);
    expect(states.any((s) => s.phase == DownloadPhase.paused && s.done == 0), true);
    expect(states.last.done, 2);
    final leftovers = Directory('${dir.path}/audios').listSync().where((f) => f.path.endsWith('.part'));
    expect(leftovers, isEmpty);
  });

  test('prioritize moves file to front', () async {
    gate = Completer<void>();
    dl.start([
      {'id': 1, 'song_url': 'storage/a.mp3'},
      {'id': 2, 'song_url': 'storage/b.mp3'},
      {'id': 3, 'song_url': 'storage/c.mp3'},
    ]);
    await pumpUntil(() => fetched.isNotEmpty);
    dl.prioritize('c.mp3');
    gate!.complete();
    await pumpUntil(() => states.isNotEmpty && states.last.phase == DownloadPhase.finished);
    expect(fetched[1], '${host}storage/c.mp3');
  });

  test('deleteOrphans removes unknown files', () {
    Directory('${dir.path}/audios').createSync(recursive: true);
    audio('old.mp3').writeAsStringSync('x');
    audio('a.mp3').writeAsStringSync('x');
    dl.deleteOrphans(raw);
    final names = Directory('${dir.path}/audios').listSync().map((f) => f.uri.pathSegments.last).toList();
    expect(names, ['a.mp3']);
  });
}
