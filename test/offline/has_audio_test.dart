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
}
