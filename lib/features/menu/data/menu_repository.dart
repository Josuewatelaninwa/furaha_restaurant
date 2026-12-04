import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';

/// Les appels à l'API pour le menu (catégories et plats).
class MenuRepository {
  MenuRepository(this._dio);

  final Dio _dio;

  /// Garde-fou : au plus 50 pages de 100 plats.
  static const _maxPages = 50;

  /// GET /categories → `{data: [...]}` (liste complète, sans pagination).
  Future<List<Category>> categories() async {
    final json = await requestJson(() => _dio.get<Object?>('/categories'));
    return parseApi(
      () => [for (final item in json.mapList('data')) Category.fromJson(item)],
    );
  }

  /// Tous les plats, page après page (100 par page, le maximum de l'API).
  Future<List<MenuItem>> allMenuItems() async {
    final items = <MenuItem>[];
    for (var page = 1; page <= _maxPages; page++) {
      final json = await requestJson(
        () => _dio.get<Object?>(
          '/menu-items',
          queryParameters: {'per_page': 100, 'page': page},
        ),
      );
      final result = parseApi(
        () => Paginated.fromJson(json, MenuItem.fromJson),
      );
      items.addAll(result.items);
      if (!result.hasMore) {
        break;
      }
    }
    return items;
  }

  /// Le menu complet. Les deux appels se suivent : plus simple à suivre en
  /// cas d'erreur, et le menu est rechargé rarement.
  Future<Menu> menu() async {
    final categories = await this.categories();
    final items = await allMenuItems();
    return Menu(categories: categories, items: items);
  }

  /// PATCH /menu-items/{id}/availability (cuisine et admin).
  Future<MenuItem> setAvailability(
    int menuItemId, {
    required bool disponible,
  }) async {
    final json = await requestJson(
      () => _dio.patch<Object?>(
        '/menu-items/$menuItemId/availability',
        data: {'disponible': disponible},
      ),
    );
    return parseApi(() => MenuItem.fromJson(json.requireMap('data')));
  }

  /// POST /categories (sans [id]) ou PATCH /categories/{id} (admin).
  Future<Category> saveCategory(String nom, {int? id}) async {
    final json = await requestJson(
      () => id == null
          ? _dio.post<Object?>('/categories', data: {'nom': nom})
          : _dio.patch<Object?>('/categories/$id', data: {'nom': nom}),
    );
    return parseApi(() => Category.fromJson(json.requireMap('data')));
  }

  /// DELETE /categories/{id} : refusé (409) si elle contient des plats.
  Future<void> deleteCategory(int id) =>
      requestVoid(() => _dio.delete<Object?>('/categories/$id'));

  /// POST /menu-items (sans [id]) ou PATCH /menu-items/{id} (admin).
  Future<MenuItem> saveMenuItem(MenuItemInput input, {int? id}) async {
    final json = await requestJson(
      () => id == null
          ? _dio.post<Object?>('/menu-items', data: input.toJson())
          : _dio.patch<Object?>('/menu-items/$id', data: input.toJson()),
    );
    return parseApi(() => MenuItem.fromJson(json.requireMap('data')));
  }

  /// DELETE /menu-items/{id} : refusé (409) si le plat figure dans une
  /// commande (on le rend alors indisponible).
  Future<void> deleteMenuItem(int id) =>
      requestVoid(() => _dio.delete<Object?>('/menu-items/$id'));
}

/// Ce que l'administration saisit pour créer ou modifier un plat.
class MenuItemInput {
  const MenuItemInput({
    required this.categoryId,
    required this.nom,
    required this.priceInCents,
    required this.disponible,
    this.description,
  });

  final int categoryId;
  final String nom;
  final String? description;

  /// Le prix en centimes (1250 pour 12,50) : pas d'erreur d'arrondi.
  final int priceInCents;
  final bool disponible;

  Map<String, Object?> toJson() => {
    'category_id': categoryId,
    'nom': nom,
    'description': description,
    'prix': priceInCents / 100,
    'disponible': disponible,
  };
}

final menuRepositoryProvider = Provider<MenuRepository>(
  (ref) => MenuRepository(ref.watch(dioProvider)),
);

/// Le menu, rechargé à chaque ouverture d'un écran qui l'utilise.
final menuProvider = FutureProvider.autoDispose<Menu>(
  (ref) => ref.watch(menuRepositoryProvider).menu(),
);
