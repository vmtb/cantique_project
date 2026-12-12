import 'dart:convert';
import 'dart:io';

import 'package:cantique/models/cantique_model.dart';
import 'package:cantique/offline/offline_providers.dart';
import 'package:flutter_test/flutter_test.dart';

CantiqueModel cantique(String songUrl) => CantiqueModel.fromMap(
    {'id': 1, 'numero': 1, 'title': 't', 'song_url': songUrl, 'melodie': '*', 'active': 1});

void main() {
  test('hasAudio is false when server song_url is empty', () {
    expect(cantiqueHasAudio(cantique('')), false);
  });

  test('hasAudio is true when server song_url is set', () {
    expect(cantiqueHasAudio(cantique('storage/a.mp3')), true);
  });

  group('isValidCantiqueList', () {
    final good = {'id': 1, 'numero': 1, 'title': 't', 'song_url': '', 'melodie': '*', 'active': 1, 'couplets': []};
    test('accepts real hymns', () => expect(isValidCantiqueList([good]), true));
    test('rejects empty list', () => expect(isValidCantiqueList([]), false));
    test('rejects ids sent as strings', () => expect(isValidCantiqueList([{...good, 'id': '1'}]), false));
    test('bundled snapshot is valid', () {
      final body = jsonDecode(File('assets/data/cantiques.json').readAsStringSync());
      expect(isValidCantiqueList(body), true);
    });
    test('rejects non-hymn entries', () => expect(isValidCantiqueList([1, 2]), false));
  });
}
