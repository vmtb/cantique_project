import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/app_const.dart';
import 'audio_downloader.dart';
import 'audio_labels.dart';
import 'offline_providers.dart';

/// Bandeau de l'Accueil : avancement du téléchargement des audios pour l'écoute hors connexion.
class DownloadBanner extends ConsumerStatefulWidget {
  const DownloadBanner({Key? key}) : super(key: key);

  @override
  ConsumerState<DownloadBanner> createState() => _DownloadBannerState();
}

class _DownloadBannerState extends ConsumerState<DownloadBanner> {
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(downloadStatusProvider);

    if (status.phase == DownloadPhase.finished && _hideTimer == null) {
      _hideTimer = Timer(const Duration(seconds: 4), () {
        _hideTimer = null;
        final current = ref.read(downloadStatusProvider);
        if (current.phase == DownloadPhase.finished) {
          ref.read(downloadStatusProvider.notifier).state =
              DownloadStatus(current.done, current.total, DownloadPhase.idle);
        }
      });
    }

    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF1E2A3A) : const Color(0xFFE6EEF8);
    final fg = dark ? Colors.white : primaryColor_;

    Widget? content;
    switch (status.phase) {
      case DownloadPhase.idle:
        content = null;
        break;
      case DownloadPhase.finished:
        content = Row(children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(bannerLabel(DownloadPhase.finished),
                style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
          ),
        ]);
        break;
      case DownloadPhase.downloading:
      case DownloadPhase.paused:
      case DownloadPhase.incomplete:
        final paused = status.phase != DownloadPhase.downloading;
        final action = bannerAction(status.phase);
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(status.phase == DownloadPhase.incomplete ? Icons.error_outline : (paused ? Icons.wifi_off : Icons.download_rounded), color: fg, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                bannerLabel(status.phase),
                style: TextStyle(color: fg, fontSize: 13),
              ),
            ),
            Text("${status.done}/${status.total} musiques", style: TextStyle(color: fg, fontWeight: FontWeight.bold)),
          ]),
          if (action != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => ref.read(offlineProvider).retryDownloads(),
                icon: Icon(Icons.refresh, color: fg, size: 18),
                label: Text(action, style: TextStyle(color: fg, fontWeight: FontWeight.bold)),
              ),
            ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: status.total == 0 ? 0 : status.done / status.total,
              minHeight: 5,
              backgroundColor: fg.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation(paused ? Colors.orange : fg),
            ),
          ),
        ]);
        break;
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      child: content == null
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              color: bg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: content,
            ),
    );
  }
}
