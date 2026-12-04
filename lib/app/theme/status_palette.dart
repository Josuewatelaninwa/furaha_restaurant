import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:material_ui/material_ui.dart';

/// Couleurs d'une pastille de statut : fond et texte.
class StatusColors {
  const StatusColors(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// Les couleurs des statuts, choisies une seule fois pour toute l'app.
///
/// Chaque couple fond / texte respecte le contraste WCAG AA (4,5:1) :
/// - à valider : doré, texte noir (il faut agir) ;
/// - en préparation : orange doux du thème ;
/// - prête : bleu de la charte, texte blanc (5,8:1) ;
/// - annulée : rouge de la charte, texte blanc (5:1) ;
/// - les autres : gris neutres du thème.
abstract final class StatusPalette {
  static StatusColors order(OrderStatus status, ColorScheme scheme) =>
      switch (status) {
        OrderStatus.aValider => const StatusColors(
          BrandColors.gold,
          BrandColors.black,
        ),
        OrderStatus.enAttente => StatusColors(
          scheme.surfaceContainerHighest,
          scheme.onSurface,
        ),
        OrderStatus.enPreparation => StatusColors(
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
        OrderStatus.prete => const StatusColors(
          BrandColors.blue,
          BrandColors.white,
        ),
        OrderStatus.servie => StatusColors(
          scheme.surfaceContainerHigh,
          scheme.onSurface,
        ),
        OrderStatus.payee => StatusColors(
          scheme.surfaceContainerHigh,
          scheme.onSurfaceVariant,
        ),
        OrderStatus.annulee => const StatusColors(
          BrandColors.red,
          BrandColors.white,
        ),
      };

  static StatusColors table(TableStatus status, ColorScheme scheme) =>
      switch (status) {
        TableStatus.libre => StatusColors(
          scheme.surfaceContainerHighest,
          scheme.onSurface,
        ),
        TableStatus.occupee => StatusColors(
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
      };
}
