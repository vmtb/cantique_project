import '../models/couplet_model.dart';

/// Intitulé de chaque couplet, dans l'ordre : « Couplet 1 », « Refrain », « Couplet 2 »…
/// Les refrains ne comptent pas dans la numérotation.
List<String> coupletLabels(List<Couplet> couplets) {
  var n = 0;
  return [
    for (final c in couplets) c.refrain == 1 ? 'Refrain' : 'Couplet ${++n}',
  ];
}
