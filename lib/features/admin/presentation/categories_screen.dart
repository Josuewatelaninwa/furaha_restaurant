import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/features/admin/presentation/menu_forms.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:material_ui/material_ui.dart';

/// Les catégories du menu : ajouter, renommer, supprimer (une catégorie
/// vide seulement).
///
/// Trois présentations : liste (d'origine), cartes (image en bandeau) ou
/// grille (tuiles). L'image d'une catégorie est la photo de l'un de ses
/// plats (l'API n'en prévoit pas pour les catégories).
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider);
    final mode = ref.watch(displayModeProvider(DisplayModule.categories));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catégories'),
        actions: const [DisplayModeButton(module: DisplayModule.categories)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle catégorie'),
      ),
      body: AsyncValueView(
        value: menu,
        onRetry: () => ref.invalidate(menuProvider),
        data: (menu) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(menuProvider.future)),
          child: menu.categories.isEmpty
              ? const EmptyListView(
                  icon: Icons.category_outlined,
                  message: 'Aucune catégorie. Commencez par en créer une.',
                )
              : GroupedCollection(
                  layout: switch (mode) {
                    DisplayMode.grid => CollectionLayout.grid,
                    DisplayMode.cards => CollectionLayout.cards,
                    _ => CollectionLayout.list,
                  },
                  gridAspectRatio: 0.9,
                  // En bas, de la place pour le bouton flottant.
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  groups: [
                    CollectionGroup(
                      children: [
                        for (final category in menu.categories)
                          CategoryEntry(
                            category: category,
                            items: menu.items,
                            mode: mode,
                            onTap: () => _open(context, ref, category),
                          ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref, [
    Category? category,
  ]) async {
    final message = await showCategoryForm(context, category: category);
    if (message != null && context.mounted) {
      ref.invalidate(menuProvider);
      showMessage(context, message);
    }
  }
}

/// Une catégorie dans la présentation [mode] : son image, son nom et son
/// nombre de plats. Toucher la catégorie ouvre son formulaire.
class CategoryEntry extends StatelessWidget {
  const CategoryEntry({
    super.key,
    required this.category,
    required this.items,
    required this.mode,
    required this.onTap,
  });

  final Category category;

  /// Les plats du menu (pour l'image et le nombre de plats).
  final List<MenuItem> items;
  final DisplayMode mode;
  final VoidCallback onTap;

  /// « Aucun plat », « 1 plat », « 3 plats ».
  String get countLabel {
    final count =
        category.menuItemsCount ??
        items.where((item) => item.category?.id == category.id).length;
    return switch (count) {
      0 => 'Aucun plat',
      1 => '1 plat',
      _ => '$count plats',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cover = CategoryCover(category: category, items: items);
    switch (mode) {
      case DisplayMode.grid:
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cover),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.nom,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        countLabel,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      case DisplayMode.cards:
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(aspectRatio: 3, child: cover),
                ListTile(
                  title: Text(category.nom),
                  subtitle: Text(countLabel),
                  trailing: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        );
      default:
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox.square(dimension: 48, child: cover),
          ),
          title: Text(category.nom),
          subtitle: Text(countLabel),
          trailing: const Icon(Icons.edit_outlined),
          onTap: onTap,
        );
    }
  }
}
