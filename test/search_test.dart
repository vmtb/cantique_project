import 'package:cantique/models/cantique_model.dart';
import 'package:cantique/models/couplet_model.dart';
import 'package:cantique/utils/search.dart';
import 'package:flutter_test/flutter_test.dart';

CantiqueModel cant(int numero, String title, List<String> couplets) => CantiqueModel(
      id: numero,
      numero: numero,
      title: title,
      song_url: '',
      melodie: '*',
      active: 1,
      couplets: [
        for (var i = 0; i < couplets.length; i++)
          Couplet(id: i, ordre: i, contenu: couplets[i], cantique_id: numero, refrain: 0),
      ],
    );

final all = [
  cant(22, 'E zin na Jehova', ['E zin na Jehova\r\nBo sọ zin na Jesu']),
  cant(23, 'Yẹwhe tẹ wẹ sọ Jehova?', ['Yẹwhe tẹ wẹ sọ Jehova?\r\nAhọlu Ganhunupo']),
  cant(65, "Mi na pe 'gbẹ lọ mẹ", ["Mi na pe 'gbẹ lọ mẹ\r\nDandan mi dọ Nisẹ"]),
  cant(123, 'Ahọlu daho', ['Ahọlu daho wẹ Jesu']),
];

List<int> nums(String q) => searchCantiques(all, q).map((c) => c.numero).toList();

void main() {
  test('normalize enlève points souscrits, accents, apostrophes et majuscules', () {
    expect(normalizeSearch("Yẹwhe tẹ wẹ sọ"), 'yewhe te we so');
    expect(normalizeSearch("ṢIGBA 'gbẹ"), 'sigba gbe');
    expect(normalizeSearch('Mélodie  à'), 'melodie a');
  });

  test('requête vide : aucun résultat (l\'écran affiche alors toute la liste)', () {
    expect(nums('  '), isEmpty);
  });

  test('sans les lettres spéciales, on trouve quand même', () {
    expect(nums('yewhe'), [23]);
  });

  test('cherche aussi dans les paroles, après les titres', () {
    expect(nums('ahọlu'), [123, 23]);
  });

  test('par numéro : le cantique exact en premier', () {
    expect(nums('23').first, 23);
    expect(nums('123').first, 123);
  });

  test('aucune correspondance : liste vide, pas tous les cantiques', () {
    expect(nums('zzzz'), isEmpty);
  });

  test('plusieurs mots : tous doivent être présents', () {
    expect(nums('jesu zin'), [22]);
  });
}
