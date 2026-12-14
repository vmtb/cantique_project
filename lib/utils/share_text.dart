import '../models/cantique_model.dart';
import 'couplet_labels.dart';

/// Texte d'un cantique prêt à partager (WhatsApp, SMS, e-mail…), couplets dans l'ordre.
String cantiqueShareText(CantiqueModel cantique) {
  final couplets = [...?cantique.couplets]..sort((a, b) => a.ordre.compareTo(b.ordre));
  final labels = coupletLabels(couplets);
  final melodie = cantique.melodie.trim();
  final parts = <String>[
    'Cantique ${cantique.numero} – ${cantique.title}'
        '${melodie.isEmpty || melodie == '*' ? '' : '\nMélodie : $melodie'}',
    for (var i = 0; i < couplets.length; i++)
      '${labels[i]}\n${couplets[i].contenu.replaceAll('\r\n', '\n').trim()}',
    '— Cantique JJC',
  ];
  return parts.join('\n\n');
}
