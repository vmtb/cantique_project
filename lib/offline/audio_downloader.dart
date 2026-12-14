import 'dart:async';
import 'dart:io';

/// incomplete : la file est vide mais des musiques n'ont pas pu être téléchargées (à réessayer).
enum DownloadPhase { idle, downloading, paused, finished, incomplete }

class DownloadStatus {
  final int done;
  final int total;
  final DownloadPhase phase;

  const DownloadStatus(this.done, this.total, this.phase);

  static const empty = DownloadStatus(0, 0, DownloadPhase.idle);

  @override
  bool operator ==(Object other) =>
      other is DownloadStatus && other.done == done && other.total == total && other.phase == phase;

  @override
  int get hashCode => Object.hash(done, total, phase);

  @override
  String toString() => 'DownloadStatus($done/$total, $phase)';
}

/// Nom du fichier local d'un audio : dernier segment du chemin serveur.
String audioFileName(String serverPath) => serverPath.split('/').last;

/// Fichier audio refusé après téléchargement. [permanent] : inutile de réessayer pendant cette session.
class InvalidAudioException implements Exception {
  final String reason;
  final bool permanent;
  InvalidAudioException(this.reason, {required this.permanent});

  @override
  String toString() => 'InvalidAudioException($reason, permanent: $permanent)';
}

/// Vérifie qu'un téléchargement est bien un audio complet (en-têtes absents : accepté).
void checkDownloadedAudio({String? contentType, int? contentLength, required int fileSize}) {
  if (contentType != null && !contentType.toLowerCase().startsWith('audio/') &&
      !contentType.toLowerCase().startsWith('application/octet-stream')) {
    throw InvalidAudioException('type $contentType', permanent: true);
  }
  if (contentLength != null && contentLength >= 0 && contentLength != fileSize) {
    throw InvalidAudioException('taille $fileSize/$contentLength', permanent: false);
  }
}

bool _never(Object error) => false;

class _Job {
  final String name;
  final String url;
  _Job(this.name, this.url);
}

/// Télécharge, un par un, les audios des cantiques qui ne sont pas encore sur le téléphone.
class AudioDownloader {
  AudioDownloader({
    required this.dir,
    required this.host,
    required this.fetch,
    required this.onStatus,
    this.retryDelay = const Duration(seconds: 30),
    this.isPermanent = _never,
  });

  final Directory dir;
  final String host;
  final Future<void> Function(String url, String savePath) fetch;
  final void Function(DownloadStatus) onStatus;
  final Duration retryDelay;

  /// Erreur définitive (fichier absent du serveur, contenu invalide) : on passe au fichier suivant,
  /// il sera retenté au prochain `start` (prochaine synchronisation). Sinon : pause, nouvel essai.
  final bool Function(Object error) isPermanent;

  List<_Job> _queue = [];
  int _done = 0;
  int _total = 0;
  bool _running = false;
  bool _downloadedAny = false;
  bool _disposed = false;
  Timer? _retry;
  List<dynamic>? _lastRaw;

  Directory get _audioDir => Directory('${dir.path}/audios');

  String pathFor(String fileName) => '${_audioDir.path}/$fileName';

  bool isLocal(String fileName) => fileName.isNotEmpty && File(pathFor(fileName)).existsSync();

  void start(List<dynamic> raw) {
    if (_disposed) return;
    _lastRaw = raw;
    _retry?.cancel();
    _audioDir.createSync(recursive: true);
    final jobs = <_Job>[];
    for (final e in raw) {
      final path = (e is Map ? e['song_url'] : null) as String? ?? '';
      if (path.isEmpty) continue;
      jobs.add(_Job(audioFileName(path), host + path));
    }
    _total = jobs.length;
    _done = jobs.where((j) => isLocal(j.name)).length;
    _queue = jobs.where((j) => !isLocal(j.name)).toList();
    if (_queue.isEmpty) {
      if (!_running) _emit(DownloadPhase.idle);
      return;
    }
    _emit(DownloadPhase.downloading);
    if (!_running) _run();
  }

  /// Relance tout de suite (bouton « Reprendre ») : sans attendre la prochaine tentative automatique,
  /// et en réessayant aussi les fichiers abandonnés.
  void retryNow() {
    final raw = _lastRaw;
    if (_disposed || _running || raw == null) return;
    start(raw);
  }

  void prioritize(String fileName) {
    final i = _queue.indexWhere((j) => j.name == fileName);
    if (i <= 0) return;
    _queue.insert(0, _queue.removeAt(i));
  }

  void deleteOrphans(List<dynamic> raw) {
    if (!_audioDir.existsSync()) return;
    final keep = <String>{};
    for (final e in raw) {
      final path = (e is Map ? e['song_url'] : null) as String? ?? '';
      if (path.isNotEmpty) keep.add(audioFileName(path));
    }
    for (final f in _audioDir.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      if (name.endsWith('.part')) continue;
      if (!keep.contains(name)) f.deleteSync();
    }
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
  }

  Future<void> _run() async {
    _running = true;
    while (_queue.isNotEmpty && !_disposed) {
      final job = _queue.first;
      final part = File('${pathFor(job.name)}.part');
      try {
        if (part.existsSync()) part.deleteSync();
        await fetch(job.url, part.path);
        if (_disposed) break;
        part.renameSync(pathFor(job.name));
        _queue.removeWhere((j) => j.name == job.name);
        _done++;
        _downloadedAny = true;
        if (_queue.isNotEmpty) _emit(DownloadPhase.downloading);
      } catch (error) {
        if (part.existsSync()) part.deleteSync();
        if (isPermanent(error)) {
          _queue.removeWhere((j) => j.name == job.name);
          continue;
        }
        _running = false;
        if (_disposed) return;
        _emit(DownloadPhase.paused);
        _retry = Timer(retryDelay, () {
          if (_disposed || _queue.isEmpty) return;
          _emit(DownloadPhase.downloading);
          _run();
        });
        return;
      }
    }
    _running = false;
    if (!_disposed && _queue.isEmpty) {
      final allLocal = _done >= _total;
      _emit(!allLocal
          ? DownloadPhase.incomplete
          : (_downloadedAny ? DownloadPhase.finished : DownloadPhase.idle));
    }
  }

  void _emit(DownloadPhase phase) => onStatus(DownloadStatus(_done, _total, phase));
}
