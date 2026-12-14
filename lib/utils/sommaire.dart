import '../models/cantique_model.dart';
import 'search.dart';

/// Lettre du sommaire d'un titre : première lettre sans point souscrit, accent ni apostrophe
/// (« Ọdona » → O, « 'Klunọ » → K). « # » si le titre ne commence par aucune lettre.
String sommaireInitial(String title) {
  final plain = normalizeSearch(title);
  if (plain.isEmpty) return '#';
  final c = plain[0].toUpperCase();
  return RegExp('[A-Z]').hasMatch(c) ? c : '#';
}

/// Sommaire alphabétique : une entrée par lettre (A→Z puis #), titres triés dans chaque lettre.
List<Map<String, List<CantiqueModel>>> buildSommaire(List<CantiqueModel> all) {
  final groups = <String, List<CantiqueModel>>{};
  for (final c in all) {
    groups.putIfAbsent(sommaireInitial(c.title), () => []).add(c);
  }
  final keys = groups.keys.toList()
    ..sort((a, b) => a == '#' ? 1 : (b == '#' ? -1 : a.compareTo(b)));
  return [
    for (final k in keys)
      {
        k: groups[k]!
          ..sort((a, b) {
            final t = normalizeSearch(a.title).compareTo(normalizeSearch(b.title));
            return t != 0 ? t : a.numero.compareTo(b.numero);
          })
      }
  ];
}
