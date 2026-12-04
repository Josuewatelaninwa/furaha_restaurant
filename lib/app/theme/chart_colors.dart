import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Les couleurs des graphiques du tableau de bord, choisies une seule fois.
///
/// Elles ont été vérifiées avec un outil de contrôle des palettes :
/// contraste d'au moins 3:1 avec le fond des cartes, dans les deux thèmes.
/// Les textes (valeurs, légendes, axes) n'utilisent jamais ces couleurs :
/// ils gardent les couleurs de texte du thème.
abstract final class ChartColors {
  /// Les barres (une seule série : une seule couleur).
  static Color bar(ColorScheme scheme) => scheme.brightness == Brightness.dark
      ? BrandColors.chartOrangeDark
      : BrandColors.chartOrangeLight;

  /// Les lignes de repère, très discrètes (1 pixel).
  static Color grid(ColorScheme scheme) => scheme.outlineVariant;

  /// Variation favorable (accompagnée d'une flèche, jamais seule).
  static Color good(ColorScheme scheme) => scheme.brightness == Brightness.dark
      ? BrandColors.successDark
      : BrandColors.successLight;

  /// Variation défavorable (accompagnée d'une flèche, jamais seule).
  static Color bad(ColorScheme scheme) => scheme.error;
}
