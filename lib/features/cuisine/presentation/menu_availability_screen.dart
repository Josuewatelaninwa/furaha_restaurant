import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/admin/presentation/menu_forms.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/dish_views.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// La disponibilité des plats : la cuisine signale un plat épuisé, et les
/// serveurs ne peuvent plus le commander (le menu QR le masque aussi).
///
/// Avec [editable] (administration), le même écran gère aussi le menu :
/// nouveau plat, modification ou suppression d'un plat, catégories.
///
/// Trois présentations, au choix de chacun : liste (d'origine), cartes
/// (grande photo et description) ou grille (tuiles avec photo).
class MenuAvailabilityScreen extends ConsumerStatefulWidget {
  const MenuAvailabilityScreen({super.key, this.editable = false});

  /// Vrai pour l'administration : le menu se modifie depuis cet écran.
  final bool editable;

  @override
  ConsumerState<MenuAvailabilityScreen> createState() =>
      _MenuAvailabilityScreenState();
}

class _MenuAvailabilityScreenState
    extends ConsumerState<MenuAvailabilityScreen> {
  /// Disponibilités changées depuis le dernier chargement du menu.
  final _changed = <int, bool>{};

  /// Plats dont le changement est en cours d'envoi.
  final _sending = <int>{};

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuProvider);
    final editable = widget.editable;
    final mode = ref.watch(displayModeProvider(DisplayModule.menuItems));
    return Scaffold(
      appBar: AppBar(
        title: Text(editable ? 'Menu' : 'Disponibilité des plats'),
        actions: [
          if (editable)
            IconButton(
              tooltip: 'Catégories',
              icon: const Icon(Icons.category_outlined),
              onPressed: () =>
                  context.push(AppRoutes.categories(UserRole.admin)),
            ),
          const DisplayModeButton(module: DisplayModule.menuItems),
          const AccountButton(),
        ],
      ),
      floatingActionButton: switch (menu.value) {
        final menu? when editable => FloatingActionButton.extended(
          onPressed: () => _openForm(menu),
          icon: const Icon(Icons.add),
          label: const Text('Nouveau plat'),
        ),
        _ => null,
      },
      body: AsyncValueView(
        value: menu,
        onRetry: () => ref.invalidate(menuProvider),
        data: (menu) => RefreshIndicator(
          onRefresh: () => runWithMessage(context, () async {
            final fresh = await ref.refresh(menuProvider.future);
            _changed.clear();
            return fresh;
          }),
          child: menu.items.isEmpty
              ? EmptyListView(
                  icon: Icons.restaurant_menu,
                  message: editable
                      ? 'Le menu est vide. Créez une catégorie, puis un '
                            'premier plat.'
                      : 'Le menu est vide.',
                )
              : GroupedCollection(
                  layout: switch (mode) {
                    DisplayMode.grid => CollectionLayout.grid,
                    DisplayMode.cards => CollectionLayout.cards,
                    _ => CollectionLayout.list,
                  },
                  dividers: false,
                  // En bas, de la place pour le bouton flottant.
                  padding: EdgeInsets.fromLTRB(16, 8, 16, editable ? 96 : 24),
                  groups: [
                    for (final (title, items) in _groups(menu))
                      CollectionGroup(
                        title: title,
                        children: [
                          for (final item in items) _entry(item, menu, mode),
                        ],
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Un plat dans la présentation [mode] : en liste, la ligne d'origine ;
  /// en cartes et en grille, la même action (interrupteur de disponibilité,
  /// formulaire pour l'administration).
  Widget _entry(MenuItem item, Menu menu, DisplayMode mode) {
    if (mode != DisplayMode.grid && mode != DisplayMode.cards) {
      return _tile(item, menu);
    }
    final available = _changed[item.id] ?? item.disponible;
    final toggle = Switch(
      value: available,
      onChanged: _sending.contains(item.id)
          ? null
          : (value) => _setAvailability(item, value),
    );
    final action = Semantics(
      label: available ? '${item.nom}, disponible' : '${item.nom}, épuisé',
      child: toggle,
    );
    // Administration : toucher le plat ouvre son formulaire. Cuisine :
    // toucher le plat change sa disponibilité, comme en liste.
    final VoidCallback? onTap = widget.editable
        ? () => _openForm(menu, item)
        : _sending.contains(item.id)
        ? null
        : () => _setAvailability(item, !available);
    return mode == DisplayMode.grid
        ? DishGridTile(
            item: item,
            available: available,
            action: action,
            onTap: onTap,
          )
        : DishCard(
            item: item,
            available: available,
            action: action,
            onTap: onTap,
          );
  }

  /// Les plats rangés par catégorie, dans l'ordre des catégories.
  List<(String, List<MenuItem>)> _groups(Menu menu) {
    final groups = <(String, List<MenuItem>)>[
      for (final category in menu.categories)
        (
          category.nom,
          [
            for (final item in menu.items)
              if (item.category?.id == category.id) item,
          ],
        ),
    ];
    final known = {for (final category in menu.categories) category.id};
    final others = [
      for (final item in menu.items)
        if (!known.contains(item.category?.id)) item,
    ];
    return [
      for (final group in groups)
        if (group.$2.isNotEmpty) group,
      if (others.isNotEmpty) ('Autres', others),
    ];
  }

  Widget _tile(MenuItem item, Menu menu) {
    final available = _changed[item.id] ?? item.disponible;
    final onChanged = _sending.contains(item.id)
        ? null
        : (bool value) => _setAvailability(item, value);
    if (widget.editable) {
      // Administration : toucher le plat ouvre son formulaire ;
      // l'interrupteur garde son rôle (disponible ou épuisé).
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: DishThumbnail(item: item, dimmed: !available),
        title: Text(item.nom),
        subtitle: Text(
          available
              ? formatMoney(item.prix)
              : '${formatMoney(item.prix)} · Épuisé',
        ),
        trailing: Switch(value: available, onChanged: onChanged),
        onTap: () => _openForm(menu, item),
      );
    }
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      // Toucher la miniature ouvre la photo ; le reste de la ligne change
      // la disponibilité.
      secondary: DishThumbnail(item: item, dimmed: !available),
      title: Text(item.nom),
      subtitle: Text(
        available
            ? formatMoney(item.prix)
            : '${formatMoney(item.prix)} · Épuisé',
      ),
      value: available,
      onChanged: onChanged,
    );
  }

  /// Formulaire d'un plat (nouveau si [item] est `null`), puis menu rechargé.
  Future<void> _openForm(Menu menu, [MenuItem? item]) async {
    if (menu.categories.isEmpty) {
      showMessage(context, 'Créez d’abord une catégorie (bouton Catégories).');
      return;
    }
    final message = await showMenuItemForm(
      context,
      item: item,
      categories: menu.categories,
    );
    if (message != null && mounted) {
      _changed.clear();
      ref.invalidate(menuProvider);
      showMessage(context, message);
    }
  }

  Future<void> _setAvailability(MenuItem item, bool available) async {
    setState(() {
      _sending.add(item.id);
      // Affiché tout de suite ; annulé si l'API refuse.
      _changed[item.id] = available;
    });
    try {
      final updated = await ref
          .read(menuRepositoryProvider)
          .setAvailability(item.id, disponible: available);
      if (mounted) {
        setState(() => _changed[item.id] = updated.disponible);
        showMessage(
          context,
          updated.disponible
              ? '${item.nom} est de nouveau disponible.'
              : '${item.nom} est signalé comme épuisé.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _changed[item.id] = item.disponible);
        showMessage(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _sending.remove(item.id));
      }
    }
  }
}
