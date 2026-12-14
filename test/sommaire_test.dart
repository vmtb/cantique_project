import 'package:cantique/models/cantique_model.dart';
import 'package:cantique/utils/sommaire.dart';
import 'package:flutter_test/flutter_test.dart';

CantiqueModel cant(int numero, String title) =>
    CantiqueModel(id: numero, numero: numero, title: title, song_url: '', melodie: '*', active: 1, couplets: []);

void main() {
  test('chaque cantique a une lettre, même avec apostrophe ou lettre spéciale', () {
    expect(sommaireInitial("Ọdona Edẹn' tọn lọ"), 'O');
    expect(sommaireInitial("'Klunọ wẹ awiyan mitọn"), 'K');
    expect(sommaireInitial('Ṣigba'), 'S');
    expect(sommaireInitial('Ẹ'), 'E');
    expect(sommaireInitial('Mi wa'), 'M');
    expect(sommaireInitial('« 3 »'), '#');
  });

  test('groupes dans l\'ordre alphabétique, cantiques triés dans chaque lettre, aucun oublié', () {
    final all = [
      cant(263, "'Klunọ wẹ awiyan mitọn"),
      cant(97, "Ọdona Edẹn' tọn lọ"),
      cant(5, 'Mi dopẹ na Jehova'),
      cant(1, "Mi wa na mi 'nọ pọ"),
      cant(40, 'Oklunọ'),
    ];
    final groups = buildSommaire(all);
    expect(groups.map((g) => g.keys.single).toList(), ['K', 'M', 'O']);
    expect(groups[1]['M']!.map((c) => c.numero).toList(), [5, 1]);
    expect(groups[2]['O']!.map((c) => c.numero).toList(), [97, 40]);
    expect(groups.expand((g) => g.values.single).length, all.length);
  });
}
