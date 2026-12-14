import 'package:cantique/models/cantique_model.dart';
import 'package:cantique/models/couplet_model.dart';
import 'package:cantique/utils/share_text.dart';
import 'package:flutter_test/flutter_test.dart';

Couplet c(int ordre, int refrain, String t) =>
    Couplet(id: ordre, ordre: ordre, contenu: t, cantique_id: 1, refrain: refrain);

void main() {
  test('texte à partager : titre, mélodie, couplets et refrains, signature', () {
    final cantique = CantiqueModel(
      id: 1,
      numero: 23,
      title: 'Yẹwhe tẹ wẹ sọ Jehova?',
      song_url: '',
      melodie: 'P.M.O. Isa.46:5',
      active: 1,
      couplets: [
        c(2, 1, 'Hẹnnu mitọn lẹ,\r\nMi wa'),
        c(1, 0, 'Yẹwhe tẹ wẹ sọ Jehova?\r\nAhọlu Ganhunupo'),
        c(3, 0, 'Yẹwhe tẹ wẹ sọgan yi we'),
      ],
    );
    expect(
      cantiqueShareText(cantique),
      'Cantique 23 – Yẹwhe tẹ wẹ sọ Jehova?\n'
      'Mélodie : P.M.O. Isa.46:5\n'
      '\n'
      'Couplet 1\n'
      'Yẹwhe tẹ wẹ sọ Jehova?\n'
      'Ahọlu Ganhunupo\n'
      '\n'
      'Refrain\n'
      'Hẹnnu mitọn lẹ,\n'
      'Mi wa\n'
      '\n'
      'Couplet 2\n'
      'Yẹwhe tẹ wẹ sọgan yi we\n'
      '\n'
      '— Cantique JJC',
    );
  });

  test('sans mélodie (« * » ou vide), la ligne est omise', () {
    final cantique = CantiqueModel(
      id: 1, numero: 5, title: 'Titre', song_url: '', melodie: '*', active: 1,
      couplets: [c(1, 0, 'Ligne')],
    );
    expect(cantiqueShareText(cantique), 'Cantique 5 – Titre\n\nCouplet 1\nLigne\n\n— Cantique JJC');
  });
}
