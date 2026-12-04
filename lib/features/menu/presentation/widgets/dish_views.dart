import 'package:furaha_restaurant/app/theme/status_palette.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:material_ui/material_ui.dart';

// Les présentations « cartes » et « grille » d'un plat. La présentation
// « liste » reste propre à chaque écran (ListTile avec miniature).
//
// Dans toutes les présentations, la règle est la même :
// - toucher la photo l'agrandit (s'il y en a une) ;
// - le bouton d'action ([action]) fait l'action de l'écran (interrupteur de
//   disponibilité, bouton Ajouter…) ;
// - toucher le reste fait l'action principale de l'écran ([onTap]).

/// Le prix d'un plat, suivi de « Épuisé » s'il ne peut plus être commandé.
String dishPriceLabel(MenuItem item, {required bool available}) {
  final price = formatMoney(item.prix);
  return available ? price : '$price · Épuisé';
}

/// La pastille « Épuisé », posée sur la photo d'un plat épuisé.
class SoldOutPill extends StatelessWidget {
  const SoldOutPill({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StatusPill(
      label: 'Épuisé',
      colors: StatusColors(scheme.errorContainer, scheme.onErrorContainer),
    );
  }
}

/// La photo d'un plat avec, s'il est épuisé, une photo pâlie et la
/// pastille « Épuisé ».
class _DishPicture extends StatelessWidget {
  const _DishPicture({required this.item, required this.available});

  final MenuItem item;
  final bool available;

  @override
  Widget build(BuildContext context) {
    final photo = DishPhoto(item: item);
    if (available) {
      return photo;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: 0.5, child: photo),
        const Positioned(top: 8, left: 8, child: SoldOutPill()),
      ],
    );
  }
}

/// Un plat en grande carte : la photo en bandeau (16:9), puis le nom, la
/// description, le prix et l'action de l'écran.
class DishCard extends StatelessWidget {
  const DishCard({
    super.key,
    required this.item,
    required this.available,
    this.action,
    this.onTap,
  });

  final MenuItem item;

  /// La disponibilité affichée (elle peut changer avant la réponse de
  /// l'API, puis revenir en arrière si celle-ci refuse).
  final bool available;
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = item.description;
    final action = this.action;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _DishPicture(item: item, available: available),
          ),
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.nom, style: theme.textTheme.titleMedium),
                        if (description != null && description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Text(
                          dishPriceLabel(item, available: available),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                  if (action != null) ...[const SizedBox(width: 8), action],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un plat en tuile de grille : la photo, qui prend la place disponible,
/// puis le nom (deux lignes au plus), le prix et l'action de l'écran.
class DishGridTile extends StatelessWidget {
  const DishGridTile({
    super.key,
    required this.item,
    required this.available,
    this.action,
    this.onTap,
  });

  final MenuItem item;
  final bool available;
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final action = this.action;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // La photo rétrécit si le texte grandit (taille du texte du
          // téléphone) : la tuile ne déborde pas.
          Expanded(
            child: _DishPicture(item: item, available: available),
          ),
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.fromLTRB(10, 8, 10, action == null ? 10 : 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.nom,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatMoney(item.prix),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // L'action a sa propre ligne : le nom garde toute la largeur.
          if (action != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Align(alignment: Alignment.centerRight, child: action),
            ),
        ],
      ),
    );
  }
}
