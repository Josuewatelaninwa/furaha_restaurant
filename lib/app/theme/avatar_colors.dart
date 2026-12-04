import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/theme/status_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Les couleurs des avatars à initiales (quand une personne n'a pas de
/// photo) : quatre couples fond / texte tirés de la charte.
///
/// Chaque personne garde toujours la même couleur (choisie d'après son
/// numéro), ce qui aide à la reconnaître dans une liste. Contraste des
/// initiales (WCAG AA, 4,5:1 au moins), vérifié en clair et en sombre :
/// - pêche / noir 14,1:1 en clair, brun / pêche 9,6:1 en sombre ;
/// - gris / noir 15,9:1 en clair, gris foncé / blanc 15,1:1 en sombre ;
/// - doré / noir 10,2:1 ;
/// - bleu / blanc 5,8:1.
abstract final class AvatarColors {
  static StatusColors of(int seed, ColorScheme scheme) {
    final pairs = [
      StatusColors(scheme.primaryContainer, scheme.onPrimaryContainer),
      StatusColors(scheme.surfaceContainerHighest, scheme.onSurface),
      StatusColors(scheme.tertiary, scheme.onTertiary),
      const StatusColors(BrandColors.blue, BrandColors.white),
    ];
    return pairs[seed.abs() % pairs.length];
  }
}
