import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/theme/off_palette_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Les couleurs des graphiques du tableau de bord, choisies une seule fois.
///
/// Elles ont été vérifiées avec un outil de contrôle des palettes :
/// contraste d'au moins 3:1 avec le fond des cartes, dans les deux thèmes.
/// Les textes (valeurs, légendes, axes) n'utilisent jamais ces couleurs :
/// ils gardent les couleurs de texte du thème.
abstract final class ChartColors {
  /// Les barres (une seule série : une seule couleur) : le doré de la
  /// marque sur fond sombre (7,8:1 sur les cartes), le doré foncé sur fond
  /// clair (5,4:1), car le doré vif n'y atteindrait que 2,1:1.
  static Color bar(ColorScheme scheme) => scheme.brightness == Brightness.dark
      ? BrandColors.gold
      : BrandColors.goldDark;

  /// Les lignes de repère, très discrètes (1 pixel).
  static Color grid(ColorScheme scheme) => scheme.outlineVariant;

  /// Variation favorable (accompagnée d'une flèche, jamais seule).
  static Color good(ColorScheme scheme) => scheme.brightness == Brightness.dark
      ? OffPaletteColors.successDark
      : OffPaletteColors.successLight;

  /// Variation défavorable (accompagnée d'une flèche, jamais seule).
  static Color bad(ColorScheme scheme) => scheme.error;
}
