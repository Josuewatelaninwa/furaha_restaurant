import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Le plan de salle : une carte par table. Toucher une table ouvre la prise
/// de commande pour cette table ; le bouton « À emporter » ouvre une
/// commande sans table.
class TablesScreen extends ConsumerWidget {
  const TablesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final tables = ref.watch(tablesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tables'),
        actions: const [AccountButton()],
      ),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () =>
                  context.push(AppRoutes.newTakeawayOrder(user.role)),
              icon: const Icon(Icons.takeout_dining_outlined),
              label: const Text('À emporter'),
            ),
      body: AsyncValueView(
        value: tables,
        onRetry: () => ref.invalidate(tablesProvider),
        data: (tables) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(tablesProvider.future)),
          child: tables.isEmpty
              ? const EmptyListView(
                  icon: Icons.table_restaurant_outlined,
                  message:
                      'Aucune table pour l’instant. L’administration les '
                      'ajoute depuis son espace.',
                )
              : GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // Marge du bas : le bouton « À emporter » ne cache rien.
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 200,
                    mainAxisExtent: 128,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: tables.length,
                  itemBuilder: (context, index) {
                    final table = tables[index];
                    return TableCard(
                      table: table,
                      onTap: user == null
                          ? null
                          : () => context.push(
                              AppRoutes.newTableOrder(
                                user.role,
                                tableId: table.id,
                                numero: table.numero,
                              ),
                            ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// La carte d'une table : numéro, nombre de places et état.
class TableCard extends StatelessWidget {
  const TableCard({super.key, required this.table, this.onTap});

  final RestaurantTable table;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final places = table.capacite > 1
        ? '${table.capacite} places'
        : '${table.capacite} place';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Réduit le titre s'il est trop large (petits écrans, grands numéros),
              // au lieu de le couper sur deux lignes.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Table ${table.numero}',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              Text(
                places,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              TableStatusPill(table.statut),
            ],
          ),
        ),
      ),
    );
  }
}
