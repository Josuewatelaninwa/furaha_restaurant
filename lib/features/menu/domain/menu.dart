import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';

/// Une catégorie du menu (Entrées, Plats, Boissons…).
class Category {
  const Category({required this.id, required this.nom, this.menuItemsCount});

  /// Lit `{id, nom, menu_items_count?}`.
  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json.requireInt('id'),
    nom: json.requireString('nom'),
    menuItemsCount: json.optionalInt('menu_items_count'),
  );

  final int id;
  final String nom;

  /// Nombre de plats de la catégorie, quand l'API le fournit.
  final int? menuItemsCount;
}

/// Un plat ou une boisson du menu.
class MenuItem {
  const MenuItem({
    required this.id,
    required this.nom,
    required this.prix,
    required this.disponible,
    this.description,
    this.imageUrl,
    this.category,
  });

  /// Lit `{id, nom, description, prix, disponible, image_url, category?}`.
  factory MenuItem.fromJson(Map<String, dynamic> json) {
    final category = json.optionalMap('category');
    return MenuItem(
      id: json.requireInt('id'),
      nom: json.requireString('nom'),
      description: json.optionalString('description'),
      prix: json.requireNumber('prix'),
      disponible: json.requireBool('disponible'),
      imageUrl: json.optionalString('image_url'),
      category: category == null ? null : Category.fromJson(category),
    );
  }

  final int id;
  final String nom;
  final String? description;
  final double prix;

  /// Faux quand la cuisine a signalé le plat comme épuisé.
  final bool disponible;
  final String? imageUrl;
  final Category? category;

  MenuItem copyWith({bool? disponible}) => MenuItem(
    id: id,
    nom: nom,
    prix: prix,
    disponible: disponible ?? this.disponible,
    description: description,
    imageUrl: imageUrl,
    category: category,
  );
}

/// Le menu complet : catégories et plats, chargés ensemble.
class Menu {
  const Menu({required this.categories, required this.items});

  final List<Category> categories;
  final List<MenuItem> items;
}

/// Les règles de l'API pour la photo d'un plat (StoreMenuItemRequest et
/// UpdateMenuItemRequest) : JPG, PNG ou WebP, 2 048 Ko au plus.
///
/// L'app les vérifie avant l'envoi pour expliquer tout de suite ce qui ne
/// va pas ; le serveur vérifie de toute façon.
abstract final class MenuPhotoRules {
  /// 2 048 Ko (la règle `max:2048` de Laravel compte en kilo-octets).
  static const maxBytes = 2048 * 1024;

  /// Le message à afficher si [photo] ne respecte pas les règles, sinon
  /// `null`.
  static String? problemWith(PickedPhoto photo) {
    if (photo.format == null) {
      return 'Format non accepté$nbsp: choisissez une photo JPG, PNG ou '
          'WebP.';
    }
    if (photo.sizeInBytes > maxBytes) {
      return 'Cette photo pèse ${formatFileSize(photo.sizeInBytes)}, '
          'or le serveur accepte 2${nbsp}Mo au plus. Choisissez une photo '
          'plus légère.';
    }
    return null;
  }
}
