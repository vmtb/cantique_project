import '../models/cantique_model.dart';

const _plain = {
  'a': 'àáâäãåā',
  'e': 'ẹèéêëē',
  'i': 'ìíîïī',
  'o': 'ọòóôöõō',
  'u': 'ùúûüū',
  's': 'ṣ',
  'c': 'ç',
  'n': 'ńǹñ',
};

final Map<String, String> _toPlain = {
  for (final e in _plain.entries)
    for (final ch in e.value.split('')) ch: e.key,
};

/// Texte comparable : minuscules, sans points souscrits ni accents, sans apostrophes ni ponctuation.
/// Permet de trouver « Yẹwhe » en tapant « yewhe » sur un clavier ordinaire.
String normalizeSearch(String text) {
  final buf = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    if (rune >= 0x0300 && rune <= 0x036F) continue; // accents combinants
    final ch = String.fromCharCode(rune);
    if ("'’‘ʼ`".contains(ch)) continue;
    final plain = _toPlain[ch] ?? ch;
    buf.write(RegExp(r'[a-z0-9]').hasMatch(plain) ? plain : ' ');
  }
  return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Résultats d'une recherche, du plus pertinent au moins pertinent :
/// numéro exact, puis titre, puis paroles. Tous les mots tapés doivent être présents.
/// Requête vide : liste vide.
List<CantiqueModel> searchCantiques(List<CantiqueModel> all, String query) {
  final q = normalizeSearch(query);
  if (q.isEmpty) return [];
  final words = q.split(' ');
  bool hasAll(String text) => words.every(text.contains);

  final ranked = <MapEntry<int, CantiqueModel>>[];
  for (final c in all) {
    int? rank;
    if (q == c.numero.toString()) {
      rank = 0;
    } else if (hasAll(normalizeSearch(c.title))) {
      rank = 1;
    } else if (hasAll(normalizeSearch((c.couplets ?? []).map((e) => e.contenu).join(' ')))) {
      rank = 2;
    }
    if (rank != null) ranked.add(MapEntry(rank, c));
  }
  ranked.sort((a, b) => a.key != b.key ? a.key.compareTo(b.key) : a.value.numero.compareTo(b.value.numero));
  return [for (final e in ranked) e.value];
}
