import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/theme/off_palette_colors.dart';
import 'package:furaha_restaurant/app/theme/status_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Les couleurs des avatars à initiales (quand une personne n'a pas de
/// photo) : quatre couples fond / texte tirés du thème.
///
/// Chaque personne garde toujours la même couleur (choisie d'après son
/// numéro), ce qui aide à la reconnaître dans une liste. Contraste des
/// initiales (WCAG AA, 4,5:1 au moins), vérifié en clair et en sombre :
/// - fond teinté de doré : noir 16,4:1 en clair, blanc 12,1:1 en sombre ;
/// - gris / noir en clair, gris foncé / blanc en sombre (plus de 13:1) ;
/// - doré / noir 8,9:1 ;
/// - bleu d'information (hors palette) / blanc 5,8:1.
abstract final class AvatarColors {
  static StatusColors of(int seed, ColorScheme scheme) {
    final pairs = [
      StatusColors(scheme.primaryContainer, scheme.onPrimaryContainer),
      StatusColors(scheme.surfaceContainerHighest, scheme.onSurface),
      StatusColors(scheme.tertiary, scheme.onTertiary),
      const StatusColors(OffPaletteColors.info, BrandColors.white),
    ];
    return pairs[seed.abs() % pairs.length];
  }
}
