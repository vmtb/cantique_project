// MAQUETTE JETABLE : simulation visuelle du bandeau de téléchargement.
// Aucune vraie donnée. À supprimer avant l'implémentation réelle.
import 'dart:async';

import 'package:flutter/material.dart';

import '../utils/app_const.dart';

enum _Phase { downloading, paused, done, hidden }

class DownloadBannerSpike extends StatefulWidget {
  const DownloadBannerSpike({Key? key}) : super(key: key);

  @override
  State<DownloadBannerSpike> createState() => _DownloadBannerSpikeState();
}

class _DownloadBannerSpikeState extends State<DownloadBannerSpike> {
  static const total = 34;
  int done = 0;
  _Phase phase = _Phase.downloading;
  Timer? timer;
  bool pausedOnce = false;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() {
    timer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      setState(() {
        if (phase == _Phase.paused) {
          phase = _Phase.downloading;
        } else if (phase == _Phase.done) {
          phase = _Phase.hidden;
        } else if (phase == _Phase.hidden) {
          done = 0;
          pausedOnce = false;
          phase = _Phase.downloading;
        } else if (done == 20 && !pausedOnce) {
          pausedOnce = true;
          phase = _Phase.paused;
        } else if (done < total) {
          done++;
          if (done == total) phase = _Phase.done;
        }
      });
      final wait = phase == _Phase.downloading ? Duration.zero : const Duration(seconds: 4);
      timer = Timer(wait, _tick);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF1E2A3A) : const Color(0xFFE6EEF8);
    final fg = dark ? Colors.white : primaryColor_;

    Widget content;
    switch (phase) {
      case _Phase.hidden:
        return const SizedBox.shrink();
      case _Phase.done:
        content = Row(children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text("Tous les cantiques sont disponibles hors connexion",
                style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
          ),
        ]);
        break;
      case _Phase.paused:
      case _Phase.downloading:
        final paused = phase == _Phase.paused;
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(paused ? Icons.wifi_off : Icons.download_rounded, color: fg, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                paused
                    ? "Téléchargement en pause, reprendra avec Internet"
                    : "Téléchargement des cantiques pour l'écoute hors connexion",
                style: TextStyle(color: fg, fontSize: 13),
              ),
            ),
            Text("$done/$total", style: TextStyle(color: fg, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: done / total,
              minHeight: 5,
              backgroundColor: fg.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation(paused ? Colors.orange : fg),
            ),
          ),
        ]);
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      child: Container(
        width: double.infinity,
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: content,
      ),
    );
  }
}

/// Petite pastille dans le lecteur : audio présent sur le téléphone.
class AudioOfflineBadgeSpike extends StatelessWidget {
  const AudioOfflineBadgeSpike({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.offline_pin, color: Colors.green, size: 18),
        SizedBox(width: 6),
        Text("Disponible hors connexion", style: TextStyle(color: Colors.green, fontSize: 12)),
      ]),
    );
  }
}
