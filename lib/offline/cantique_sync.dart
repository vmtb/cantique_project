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

  Future<bool> _doSync() async {
    dynamic body;
    try {
      body = await fetchRaw();
    } catch (_) {
      return false;
    }
    if (!await store.saveIfValid(body)) return false;
    onRaw(body as List<dynamic>);
    return true;
  }
}
