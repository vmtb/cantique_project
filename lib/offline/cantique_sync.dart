import 'cantique_store.dart';

/// Lecture locale d'abord, puis mise à jour silencieuse depuis le serveur.
/// Un seul appel réseau à la fois : les appels simultanés partagent le même résultat.
class CantiqueSync {
  CantiqueSync({required this.store, required this.fetchRaw, required this.onRaw});

  final CantiqueStore store;
  final Future<dynamic> Function() fetchRaw;
  final void Function(List<dynamic> raw) onRaw;

  Future<bool>? _inFlight;

  Future<List<dynamic>> loadLocal() => store.load();

  Future<bool> sync() {
    return _inFlight ??= _doSync().whenComplete(() => _inFlight = null);
  }

  /// Ne lève jamais : réseau, disque plein ou erreur de traitement donnent `false`.
  Future<bool> _doSync() async {
    try {
      final body = await fetchRaw();
      if (!await store.saveIfValid(body)) return false;
      onRaw(body as List<dynamic>);
      return true;
    } catch (_) {
      return false;
    }
  }
}
