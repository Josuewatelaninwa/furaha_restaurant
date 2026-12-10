import 'package:material_ui/material_ui.dart';

/// Les couleurs qui ne font pas partie de la palette de la marque, gardées
/// telles quelles parce qu'elles portent un sens (statut, erreur, variation).
///
/// IDENTITE_VISUELLE.md : « Les couleurs de statut (succès, avertissement)
/// restent sobres et ne remplacent jamais le doré ou le rouge. » Elles ne
/// servent donc qu'aux pastilles, aux messages et aux flèches de variation,
/// jamais aux boutons ni aux éléments de marque.
abstract final class OffPaletteColors {
  /// Erreurs en mode sombre : le rouge de la marque (#D71920) n'atteint
  /// que 3,7:1 en petit texte sur le noir ; celui-ci atteint 6,9:1.
  static const errorOnDark = Color(0xFFFF6B6B);

  /// Information : pastille « Prête » et un des fonds d'avatar
  /// (texte blanc dessus : 5,8:1).
  static const info = Color(0xFF1F5ED8);

  /// Variation favorable du tableau de bord (toujours avec une flèche),
  /// lisible sur fond clair (5,3:1) et sur fond sombre (8,7:1).
  static const successLight = Color(0xFF1E7B34);
  static const successDark = Color(0xFF5CC97A);
}
