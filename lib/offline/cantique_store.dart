import 'dart:convert';
import 'dart:io';

/// Garde sur le téléphone la réponse JSON brute de l'API des cantiques.
/// Lecture : fichier local s'il est lisible et valide, sinon copie intégrée à l'app.
class CantiqueStore {
  CantiqueStore({required this.dir, required this.loadBundled, bool Function(dynamic body)? validate})
      : validate = validate ?? isValid;

  final Directory dir;
  final Future<String> Function() loadBundled;

  /// Règle de validité appliquée à l'écriture comme à la lecture.
  final bool Function(dynamic body) validate;

  File get _file => File('${dir.path}/cantiques.json');

  static bool isValid(dynamic body) => body is List && body.isNotEmpty;

  Future<List<dynamic>> load() async {
    final local = await _readValid(() => _file.readAsString());
    if (local != null) return local;
    final bundled = await _readValid(loadBundled);
    return bundled ?? <dynamic>[];
  }

  Future<bool> saveIfValid(dynamic body) async {
    if (!validate(body)) return false;
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(body), flush: true);
    await tmp.rename(_file.path);
    return true;
  }

  Future<List<dynamic>?> _readValid(Future<String> Function() read) async {
    try {
      final decoded = jsonDecode(await read());
      return validate(decoded) ? decoded as List<dynamic> : null;
    } catch (_) {
      return null;
    }
  }
}
