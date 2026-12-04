import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/features/admin/presentation/menu_forms.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:material_ui/material_ui.dart';

/// Les catégories du menu : ajouter, renommer, supprimer (une catégorie
/// vide seulement).
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Catégories')),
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
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // En bas, de la place pour le bouton flottant.
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: menu.categories.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final category = menu.categories[index];
                    final count =
                        category.menuItemsCount ??
                        menu.items
                            .where((item) => item.category?.id == category.id)
                            .length;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox.square(
                          dimension: 48,
                          child: CategoryCover(
                            category: category,
                            items: menu.items,
                          ),
                        ),
                      ),
                      title: Text(category.nom),
                      subtitle: Text(
                        count == 0
                            ? 'Aucun plat'
                            : count == 1
                            ? '1 plat'
                            : '$count plats',
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _open(context, ref, category),
                    );
                  },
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
