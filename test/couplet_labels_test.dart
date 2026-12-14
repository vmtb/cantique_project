import 'package:cantique/models/couplet_model.dart';
import 'package:cantique/utils/couplet_labels.dart';
import 'package:flutter_test/flutter_test.dart';

Couplet c(int id, int refrain) =>
    Couplet(id: id, ordre: id, contenu: 'texte $id', cantique_id: 1, refrain: refrain);

void main() {
  test('couplets numérotés 1, 2, 3 sans refrain', () {
    expect(coupletLabels([c(1, 0), c(2, 0), c(3, 0)]), ['Couplet 1', 'Couplet 2', 'Couplet 3']);
  });

  test('le refrain ne compte pas dans la numérotation', () {
    expect(coupletLabels([c(1, 0), c(2, 1), c(3, 0), c(4, 1)]), ['Couplet 1', 'Refrain', 'Couplet 2', 'Refrain']);
  });

  test('des refrains au texte identique restent des refrains', () {
    final r = c(2, 1);
    expect(coupletLabels([c(1, 0), r, c(3, 0), r]), ['Couplet 1', 'Refrain', 'Couplet 2', 'Refrain']);
  });
}
