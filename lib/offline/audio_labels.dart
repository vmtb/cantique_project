import 'audio_downloader.dart';

/// Texte affiché sous le titre du lecteur, selon l'état de la musique de ce cantique.
String audioBadgeLabel({required bool isLocal, required DownloadStatus status}) {
  if (isLocal) return 'Musique disponible sans Internet';
  switch (status.phase) {
    case DownloadPhase.downloading:
      return 'Musique en cours de téléchargement (${status.done}/${status.total})…';
    case DownloadPhase.paused:
      return 'Musique pas encore téléchargée : le téléchargement reprendra avec Internet';
    case DownloadPhase.idle:
    case DownloadPhase.finished:
    case DownloadPhase.incomplete:
      return 'Musique pas encore téléchargée : écoute possible avec Internet';
  }
}

/// Texte du bandeau de l'Accueil.
String bannerLabel(DownloadPhase phase) {
  switch (phase) {
    case DownloadPhase.paused:
      return 'Téléchargement des musiques en pause : il reprendra avec Internet';
    case DownloadPhase.finished:
      return 'Toutes les musiques sont téléchargées : écoute possible sans Internet';
    case DownloadPhase.incomplete:
      return 'Certaines musiques n\'ont pas pu être téléchargées';
    case DownloadPhase.downloading:
    case DownloadPhase.idle:
      return 'Téléchargement des musiques pour les écouter sans Internet. Gardez l\'application ouverte.';
  }
}

/// Bouton du bandeau pour relancer sans attendre (null : pas de bouton).
String? bannerAction(DownloadPhase phase) {
  switch (phase) {
    case DownloadPhase.paused:
      return 'Reprendre';
    case DownloadPhase.incomplete:
      return 'Réessayer';
    default:
      return null;
  }
}

const playUnavailableMessage = 'Pas de connexion : cette musique n\'est pas encore téléchargée sur le téléphone.';
