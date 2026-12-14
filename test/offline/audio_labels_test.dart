import 'package:cantique/offline/audio_downloader.dart';
import 'package:cantique/offline/audio_labels.dart';
import 'package:dio/dio.dart';
import 'package:cantique/offline/offline_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('audioBadgeLabel', () {
    test('musique sur le téléphone', () {
      expect(audioBadgeLabel(isLocal: true, status: DownloadStatus.empty),
          'Musique disponible sans Internet');
    });
    test('en cours de téléchargement : avancement affiché', () {
      expect(audioBadgeLabel(isLocal: false, status: const DownloadStatus(38, 104, DownloadPhase.downloading)),
          'Musique en cours de téléchargement (38/104)…');
    });
    test('en pause : reprendra avec Internet', () {
      expect(audioBadgeLabel(isLocal: false, status: const DownloadStatus(38, 104, DownloadPhase.paused)),
          'Musique pas encore téléchargée : le téléchargement reprendra avec Internet');
    });
    test('pas téléchargée et rien en cours : écoute avec Internet', () {
      expect(audioBadgeLabel(isLocal: false, status: const DownloadStatus(100, 104, DownloadPhase.idle)),
          'Musique pas encore téléchargée : écoute possible avec Internet');
    });
  });

  group('bannerLabel', () {
    test('téléchargement', () {
      expect(bannerLabel(DownloadPhase.downloading),
          'Téléchargement des musiques pour les écouter sans Internet. Gardez l\'application ouverte.');
    });
    test('pause', () {
      expect(bannerLabel(DownloadPhase.paused), 'Téléchargement des musiques en pause : il reprendra avec Internet');
    });
    test('incomplet', () {
      expect(bannerLabel(DownloadPhase.incomplete), 'Certaines musiques n\'ont pas pu être téléchargées');
    });
    test('bouton : Reprendre en pause, Réessayer si incomplet, rien sinon', () {
      expect(bannerAction(DownloadPhase.paused), 'Reprendre');
      expect(bannerAction(DownloadPhase.incomplete), 'Réessayer');
      expect(bannerAction(DownloadPhase.downloading), isNull);
      expect(bannerAction(DownloadPhase.finished), isNull);
    });
    test('terminé', () {
      expect(bannerLabel(DownloadPhase.finished), 'Toutes les musiques sont téléchargées : écoute possible sans Internet');
    });
  });

  test('pastille : incomplet = écoute avec Internet', () {
    expect(audioBadgeLabel(isLocal: false, status: const DownloadStatus(100, 104, DownloadPhase.incomplete)),
        'Musique pas encore téléchargée : écoute possible avec Internet');
  });

  test('message de lecture impossible sans Internet', () {
    expect(playUnavailableMessage,
        'Pas de connexion : cette musique n\'est pas encore téléchargée sur le téléphone.');
  });

  group('isPermanentAudioError', () {
    DioException http(int code) => DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: code));
    test('404 : fichier absent, on abandonne', () => expect(isPermanentAudioError(http(404)), true));
    test('503 : serveur momentanément indisponible, on réessaie', () => expect(isPermanentAudioError(http(503)), false));
    test('pas de réponse (coupure réseau), on réessaie',
        () => expect(isPermanentAudioError(DioException(requestOptions: RequestOptions(path: '/x'))), false));
  });
}
