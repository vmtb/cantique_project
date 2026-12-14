import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cantique_model.dart';
import 'audio_downloader.dart';
import 'audio_labels.dart';
import 'offline_providers.dart';

/// Pastille du lecteur : la musique est-elle sur le téléphone, en téléchargement, ou seulement en ligne ?
class AudioOfflineBadge extends ConsumerWidget {
  const AudioOfflineBadge({Key? key, required this.cantique}) : super(key: key);

  final CantiqueModel cantique;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(downloadStatusProvider);
    final offline = ref.read(offlineProvider);

    final isLocal = offline.localAudioPath(cantique) != null;
    final label = audioBadgeLabel(isLocal: isLocal, status: status);
    if (isLocal) {
      return _row(
        const Icon(Icons.offline_pin, color: Colors.green, size: 18),
        Text(label, style: const TextStyle(color: Colors.green, fontSize: 12)),
      );
    }
    if (status.phase == DownloadPhase.downloading) {
      return _row(
        const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
        Text(label, style: const TextStyle(fontSize: 12)),
      );
    }
    return _row(
      Icon(status.phase == DownloadPhase.paused ? Icons.wifi_off : Icons.cloud_download_outlined,
          color: Colors.orange, size: 18),
      Text(label, style: const TextStyle(color: Colors.orange, fontSize: 12)),
    );
  }

  Widget _row(Widget leading, Widget label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [leading, const SizedBox(width: 6), Flexible(child: label)],
        ),
      );
}
