import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';

import '../controllers/Cantique_crudControlller.dart';
import '../models/cantique_model.dart';
import '../repositories/cantique_repo.dart';
import '../utils/app_const.dart';
import '../utils/app_func.dart';
import 'audio_downloader.dart';
import 'cantique_store.dart';
import 'cantique_sync.dart';

final downloadStatusProvider = StateProvider<DownloadStatus>((ref) => DownloadStatus.empty);

final offlineProvider = Provider<OfflineService>((ref) {
  final service = OfflineService(ref);
  ref.onDispose(service.dispose);
  return service;
});

/// Un cantique a de l'audio si son chemin serveur n'est pas vide
/// (`fromMap` ajoute toujours `Urls.IHOST` devant).
bool cantiqueHasAudio(CantiqueModel c) => c.song_url != Urls.IHOST;

/// Une réponse n'est acceptée que si c'est une liste non vide dont chaque entrée est un vrai cantique.
bool isValidCantiqueList(dynamic body) {
  if (body is! List || body.isEmpty) return false;
  try {
    for (final e in body) {
      CantiqueModel.fromMap(Map<String, dynamic>.from(e as Map));
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Abandon (jusqu'au prochain essai) seulement si le fichier n'existe pas sur le serveur ou n'est pas un audio.
/// Coupure réseau, serveur momentanément indisponible : on réessaie.
bool isPermanentAudioError(Object error) {
  if (error is DioException) {
    final code = error.response?.statusCode;
    return code == 404 || code == 410;
  }
  return error is InvalidAudioException && error.permanent;
}

class OfflineService {
  OfflineService(this.ref);

  final Ref ref;
  Future<void>? _init;
  CantiqueSync? _sync;
  AudioDownloader? _downloader;

  Future<void> _ensureInit() => _init ??= _doInit();

  Future<void> _doInit() async {
    final docs = await getApplicationDocumentsDirectory();
    // iOS : le dossier cache n'est pas sauvegardé sur iCloud.
    final audioBase = Platform.isIOS ? await getApplicationCacheDirectory() : docs;
    final audioDio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
    ));
    _downloader = AudioDownloader(
      dir: audioBase,
      host: Urls.IHOST,
      isPermanent: isPermanentAudioError,
      fetch: (url, savePath) async {
        final res = await audioDio.download(url, savePath);
        checkDownloadedAudio(
          contentType: res.headers.value('content-type'),
          contentLength: int.tryParse(res.headers.value('content-length') ?? ''),
          fileSize: File(savePath).lengthSync(),
        );
      },
      onStatus: (s) => ref.read(downloadStatusProvider.notifier).state = s,
    );
    _sync = CantiqueSync(
      store: CantiqueStore(
        dir: docs,
        loadBundled: () => rootBundle.loadString('assets/data/cantiques.json'),
        validate: isValidCantiqueList,
      ),
      fetchRaw: () => ref.read(cantiqueRepo).getWhereRaw({"active": 1}),
      onRaw: (raw) {
        _publish(raw);
        _downloader!.start(raw);
        _downloader!.deleteOrphans(raw);
      },
    );
  }

  Future<void> ensureLoaded() async {
    await _ensureInit();
    if (ref.read(listCantiqueRepo).isNotEmpty) return;
    final raw = await _sync!.loadLocal();
    _publish(raw);
    _downloader!.start(raw);
  }

  Future<bool> sync() async {
    await _ensureInit();
    return _sync!.sync();
  }

  bool hasAudio(CantiqueModel c) => cantiqueHasAudio(c);

  /// Bouton « Reprendre » / « Réessayer » du bandeau.
  void retryDownloads() => _downloader?.retryNow();

  String? localAudioPath(CantiqueModel c) {
    final dl = _downloader;
    if (dl == null || !hasAudio(c)) return null;
    final name = audioFileName(c.song_url);
    return dl.isLocal(name) ? dl.pathFor(name) : null;
  }

  void prioritize(CantiqueModel c) {
    if (!hasAudio(c)) return;
    _downloader?.prioritize(audioFileName(c.song_url));
  }

  void dispose() => _downloader?.dispose();

  void _publish(List<dynamic> raw) {
    final list = <CantiqueModel>[];
    for (final e in raw) {
      try {
        list.add(CantiqueModel.fromMap(Map<String, dynamic>.from(e as Map)));
      } catch (err) {
        log("cantique ignoré (format invalide): $err");
      }
    }
    ref.read(listCantiqueRepo.notifier).state = list;
  }
}
