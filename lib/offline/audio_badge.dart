import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cantique_model.dart';
import 'audio_downloader.dart';
import 'offline_providers.dart';

/// Pastille du lecteur : audio présent sur le téléphone, ou en cours de téléchargement.
class AudioOfflineBadge extends ConsumerWidget {
  const AudioOfflineBadge({Key? key, required this.cantique}) : super(key: key);

  final CantiqueModel cantique;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(downloadStatusProvider);
    final offline = ref.read(offlineProvider);

    if (offline.localAudioPath(cantique) != null) {
      return _row(
        const Icon(Icons.offline_pin, color: Colors.green, size: 18),
        const Text("Disponible hors connexion", style: TextStyle(color: Colors.green, fontSize: 12)),
      );
    }
    if (status.phase == DownloadPhase.downloading) {
      return _row(
        const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
        const Text("Téléchargement de l'audio…", style: TextStyle(fontSize: 12)),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _row(Widget leading, Widget label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [leading, const SizedBox(width: 6), label],
        ),
      );
}
