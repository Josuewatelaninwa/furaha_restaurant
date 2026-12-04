import 'package:furaha_restaurant/app/widgets/media/network_photo.dart';
import 'package:furaha_restaurant/app/widgets/media/photo_viewer_screen.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:material_ui/material_ui.dart';

/// L'icône des plats sans photo.
const dishPlaceholderIcon = Icons.restaurant;

/// La photo d'un plat (`image_url` de l'API), qui remplit sa place : la
/// taille vient du parent (miniature, carte, grille…).
///
/// Sans photo, un emplacement avec une icône. Avec une photo et
/// [enlargeable], la toucher l'ouvre en grand.
class DishPhoto extends StatelessWidget {
  const DishPhoto({super.key, required this.item, this.enlargeable = true});

  final MenuItem item;
  final bool enlargeable;

  @override
  Widget build(BuildContext context) {
    final url = item.imageUrl;
    final photo = NetworkPhoto(url: url, placeholderIcon: dishPlaceholderIcon);
    if (!enlargeable || url == null || url.isEmpty) {
      return photo;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        photo,
        // L'effet du toucher se dessine par-dessus la photo.
        Material(
          type: MaterialType.transparency,
          child: Tooltip(
            message: 'Agrandir la photo de ${item.nom}',
            child: InkWell(
              onTap: () => showPhotoViewer(
                context,
                image: NetworkPhoto.provider(url),
                title: item.nom,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// La miniature carrée d'un plat, pour les listes (coins arrondis).
///
/// Un plat épuisé ([dimmed]) a une miniature pâlie, comme son texte.
class DishThumbnail extends StatelessWidget {
  const DishThumbnail({
    super.key,
    required this.item,
    this.size = 56,
    this.dimmed = false,
  });

  final MenuItem item;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: size,
        child: DishPhoto(item: item),
      ),
    );
    return dimmed ? Opacity(opacity: 0.5, child: thumbnail) : thumbnail;
  }
}

/// L'image d'une catégorie. L'API n'en prévoit pas : on montre la photo du
/// premier plat de la catégorie qui en a une, sinon une icône.
class CategoryCover extends StatelessWidget {
  const CategoryCover({super.key, required this.category, required this.items});

  final Category category;

  /// Les plats du menu (ceux des autres catégories sont ignorés).
  final List<MenuItem> items;

  /// L'adresse de la photo qui illustre [category], ou `null`.
  static String? urlFor(Category category, Iterable<MenuItem> items) {
    for (final item in items) {
      final url = item.imageUrl;
      if (item.category?.id == category.id && url != null && url.isNotEmpty) {
        return url;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => NetworkPhoto(
    url: urlFor(category, items),
    placeholderIcon: Icons.category_outlined,
  );
}
