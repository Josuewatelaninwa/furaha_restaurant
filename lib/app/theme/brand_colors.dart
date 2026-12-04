import 'package:material_ui/material_ui.dart';

/// Les couleurs de l'identité graphique (Catalogue Dream Company v5).
///
/// `abstract final` : cette classe ne sert qu'à ranger des constantes ;
/// on ne peut ni la créer ni en hériter.
abstract final class BrandColors {
  // --- Couleurs relevées dans le catalogue ---

  /// Fond noir des pages du catalogue.
  static const black = Color(0xFF0D0D0D);

  /// Noir des textes sur fond clair.
  static const ink = Color(0xFF111111);

  /// Orange, la couleur principale.
  static const orange = Color(0xFFF28C1B);

  /// Rouge du logo et du bandeau du slogan.
  static const red = Color(0xFFD8202A);

  /// Pêche, pour les fonds doux.
  static const peach = Color(0xFFFFD9A0);

  /// Or, pour les accents.
  static const gold = Color(0xFFE9B43A);

  /// Bleu, couleur d'accent du catalogue (réservée aux informations).
  static const blue = Color(0xFF1F5ED8);

  /// Gris clairs du catalogue.
  static const grey = Color(0xFFDDDDDD);
  static const lightGrey = Color(0xFFE8E8E8);

  static const white = Color(0xFFFFFFFF);

  // --- Adaptations pour l'écran (contraste suffisant, norme WCAG AA) ---

  /// Orange foncé pour les textes sur fond blanc : l'orange du catalogue n'y
  /// serait pas assez lisible (2,1:1), celui-ci atteint 5,4:1.
  static const orangeText = Color(0xFFA65400);

  /// Fond des cartes et des champs en mode sombre.
  static const darkCard = Color(0xFF161616);

  /// Fond des cartes et des champs en mode clair.
  static const lightCard = Color(0xFFF4F4F4);

  /// Texte secondaire en mode clair.
  static const secondaryTextLight = Color(0xFF4D4D4D);

  /// Rouge des erreurs en mode sombre : le rouge du catalogue n'est pas
  /// assez lisible en petit texte sur fond noir.
  static const errorOnDark = Color(0xFFFF6B6B);

  /// Barres des graphiques en mode clair : l'orange du catalogue n'atteint
  /// que 2,5:1 sur le fond des cartes ; celui-ci dépasse 3:1, le minimum
  /// pour un élément graphique (WCAG 1.4.11).
  static const chartOrangeLight = Color(0xFFCC6A0A);

  /// Barres des graphiques en mode sombre : un cran sous l'orange du
  /// catalogue, pour ne pas éblouir sur fond noir.
  static const chartOrangeDark = Color(0xFFE07B12);

  /// Vert « en hausse » (variation favorable), lisible sur fond clair
  /// (5,3:1) et sur fond sombre (8,7:1).
  static const successLight = Color(0xFF1E7B34);
  static const successDark = Color(0xFF5CC97A);
}
